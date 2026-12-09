// 調參工作台的頁面邏輯（tools/balance_workbench.html）。公式全部呼叫 wb_formulas.js（和 Godot 一致），
// 匯出呼叫 wb_json.js（只替換改過的值）。改過的值記在 S.changes，畫面與計算都讀「原值 + 改動」。
(function () {
	"use strict";

	const F = window.WbFormulas;
	const J = window.WbJson;
	const DATA = window.WB_DATA || { files: {}, schemas: {}, strings: {} };
	const GOLDEN = window.WB_GOLDEN || null;

	const S = {
		files: {},
		schemas: [],
		strings: DATA.strings || {},
		changes: new Map(),
		source: "",
		loadErrors: [],
		version: 0,
		memo: { version: -1, balance: null, json: {} },
	};
	let currentUpdate = null;

	// ==== 小工具 ====

	function h(tag, attrs, ...children) {
		const el = document.createElement(tag);
		for (const [key, value] of Object.entries(attrs || {})) {
			if (value === undefined || value === null || value === false) continue;
			if (key === "class") el.className = value;
			else if (key === "text") el.textContent = value;
			else if (key === "html") el.innerHTML = value;
			else if (key.startsWith("on")) el.addEventListener(key.slice(2), value);
			else el.setAttribute(key, value === true ? "" : value);
		}
		for (const child of children.flat(Infinity)) {
			if (child === null || child === undefined || child === false) continue;
			el.append(child instanceof Node ? child : document.createTextNode(String(child)));
		}
		return el;
	}
	const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
	const pct = (x, d = 1) => (Number.isFinite(x) ? (x * 100).toFixed(d) + "%" : "—");
	const num = (x, d = 2) => (Number.isFinite(x) ? String(Number(x.toFixed(d))) : "—");
	const tr = (key, fallback) => S.strings[key] || fallback || key;
	const clone = (obj) => JSON.parse(JSON.stringify(obj));

	function setPath(obj, path, value) {
		let node = obj;
		for (let i = 0; i < path.length - 1; i++) node = node[path[i]];
		node[path[path.length - 1]] = value;
	}

	// ==== 資料 ====

	function loadFiles(map, source) {
		S.files = {};
		S.loadErrors = [];
		for (const filePath of Object.keys(map).sort()) {
			try {
				S.files[filePath] = { raw: map[filePath], json: JSON.parse(map[filePath]) };
			} catch (e) {
				S.loadErrors.push(`${filePath}：${e.message}`);
			}
		}
		S.changes.clear();
		S.source = source;
		S.version++;
	}

	function loadSchemas() {
		S.schemas = [];
		for (const [schemaPath, raw] of Object.entries(DATA.schemas || {})) {
			try {
				const schema = JSON.parse(raw);
				S.schemas.push({ path: schemaPath, patterns: schema["x-data"] || [], schema: schema });
			} catch (e) {
				S.loadErrors.push(`${schemaPath}：${e.message}`);
			}
		}
	}

	// 平衡區段在哪個檔（DataLoader 規定一個區段只在一個檔）。
	function locate(section) {
		for (const filePath of Object.keys(S.files)) {
			const balance = S.files[filePath].json.balance;
			if (balance && typeof balance === "object" && section in balance) return filePath;
		}
		return null;
	}

	const changeKey = (file, path) => file + "|" + J.pathKey(path);

	function original(file, path) {
		return S.files[file] ? J.getPath(S.files[file].json, path) : undefined;
	}

	function get(file, path) {
		const key = changeKey(file, path);
		return S.changes.has(key) ? S.changes.get(key).value : original(file, path);
	}

	function set(file, path, value) {
		const key = changeKey(file, path);
		const old = original(file, path);
		if (old === value) S.changes.delete(key);
		else S.changes.set(key, { file: file, path: path, value: value, original: old });
		S.version++;
		refreshHeader();
		if (currentUpdate) currentUpdate();
	}

	// 某個檔套用改動後的內容。
	function effective(file) {
		if (S.memo.version !== S.version) S.memo = { version: S.version, balance: null, json: {} };
		if (!S.memo.json[file]) {
			const json = clone(S.files[file].json);
			for (const change of S.changes.values()) if (change.file === file) setPath(json, change.path, change.value);
			S.memo.json[file] = json;
		}
		return S.memo.json[file];
	}

	// 所有平衡區段（套用改動後）併成一個物件，和 GameData.balance 一樣。
	function balance() {
		effective(Object.keys(S.files)[0] || "");
		if (!S.memo.balance) {
			const result = {};
			for (const file of Object.keys(S.files)) {
				if (S.files[file].json.balance) Object.assign(result, effective(file).balance);
			}
			S.memo.balance = result;
		}
		return S.memo.balance;
	}

	// ==== schema（說明、範圍、enum）====

	function globMatch(pattern, file) {
		const re = new RegExp("^" + pattern.split("*").map((p) => p.replace(/[.+?^${}()|[\]\\]/g, "\\$&")).join("[^/]*") + "$");
		return re.test(file);
	}

	function resolve(root, node) {
		if (!node || !node.$ref) return node;
		let target = root;
		for (const part of node.$ref.replace(/^#\//, "").split("/")) target = target ? target[part] : undefined;
		const merged = Object.assign({}, resolve(root, target), node);
		delete merged.$ref;
		return merged;
	}

	function fieldSchema(file, path) {
		const entry = S.schemas.find((s) => s.patterns.some((p) => globMatch(p, file)));
		if (!entry) return null;
		const root = entry.schema;
		let node = root;
		for (const key of path) {
			node = resolve(root, node);
			if (!node) return null;
			if (typeof key === "number") node = node.items;
			else if (node.properties && node.properties[key]) node = node.properties[key];
			else if (node.additionalProperties && typeof node.additionalProperties === "object") node = node.additionalProperties;
			else return null;
		}
		return resolve(root, node);
	}

	// ==== 資料欄位的控制項（改的是資料檔的值；範圍受 schema 的 minimum／maximum 限制）====

	function fieldShell(file, path, label, control, extra) {
		const schema = fieldSchema(file, path) || {};
		const changed = S.changes.has(changeKey(file, path));
		const wrap = h("div", { class: "field" + (changed ? " changed" : "") });
		const reset = h("button", { class: "reset", text: "還原", title: `原值 ${JSON.stringify(original(file, path))}`, onclick: () => {
			set(file, path, original(file, path));
			rebuild();
		} });
		wrap.append(
			h("div", { class: "row" }, h("label", {}, label, " ", h("code", { text: path.slice(1).join(".") })), changed ? reset : null, extra),
			control
		);
		const help = [schema.description, schema["x-impact"]].filter(Boolean).join(" ");
		if (help) wrap.append(h("div", { class: "help", text: help }));
		return wrap;
	}

	function numberField(file, path, label, opts) {
		const value = get(file, path);
		if (typeof value !== "number") return null;
		const schema = fieldSchema(file, path) || {};
		const lo = Math.max(opts.min, schema.minimum !== undefined ? schema.minimum : -Infinity);
		const hi = Math.min(opts.max, schema.maximum !== undefined ? schema.maximum : Infinity);
		const box = h("input", { type: "number", step: "any", value: value });
		if (schema.minimum !== undefined) box.min = schema.minimum;
		if (schema.maximum !== undefined) box.max = schema.maximum;
		const slider = h("input", { type: "range", min: lo, max: hi, step: opts.step, value: value });
		let shell = null;
		const apply = (v, fromSlider) => {
			let x = Number(v);
			if (!Number.isFinite(x)) return;
			if (schema.minimum !== undefined) x = Math.max(schema.minimum, x);
			if (schema.maximum !== undefined) x = Math.min(schema.maximum, x);
			if (opts.integer) x = Math.round(x);
			if (fromSlider) box.value = x;
			else slider.value = x;
			set(file, path, x);
			shell.classList.toggle("changed", S.changes.has(changeKey(file, path)));
		};
		slider.addEventListener("input", () => apply(slider.value, true));
		box.addEventListener("change", () => apply(box.value, false));
		shell = fieldShell(file, path, label, slider, box);
		return shell;
	}

	function selectField(file, path, label, options) {
		const value = get(file, path);
		if (value === undefined) return null;
		const select = h("select", { class: "full", onchange: () => {
			set(file, path, select.value);
			rebuild();
		} }, options.map((o) => h("option", { value: o.value, text: o.label, selected: o.value === value })));
		return fieldShell(file, path, label, select);
	}

	function boolField(file, path, label) {
		const value = get(file, path);
		if (typeof value !== "boolean") return null;
		const box = h("input", { type: "checkbox", checked: value, onchange: () => {
			set(file, path, box.checked);
			rebuild();
		} });
		return fieldShell(file, path, label, h("div", {}), box);
	}

	function textField(file, path, label) {
		const value = get(file, path);
		if (typeof value !== "string") return null;
		const input = h("input", { type: "text", value: value, onchange: () => set(file, path, input.value) });
		return fieldShell(file, path, label, input);
	}

	// 曲線的種類：只能切換到「需要的參數都已在資料裡」的種類（工作台不新增鍵）。
	function curveTypeField(file, path, label, allowed) {
		const base = original(file, path) || {};
		const types = (allowed || F.CURVE_TYPES).filter((t) => F.CURVE_PARAMS[t].every((p) => typeof base[p] === "number"));
		const options = types.map((t) => ({ value: t, label: t }));
		return selectField(file, path.concat(["type"]), label, options);
	}

	const PARAM_RANGES = {
		threshold: { min: 0, max: 200, step: 0.01 },
		cap: { min: 0, max: 300, step: 0.01 },
		constant: { min: 1, max: 300, step: 1 },
		base: { min: 0, max: 300, step: 0.01 },
		half: { min: 0, max: 100, step: 0.5 },
		floor: { min: 0, max: 1, step: 0.01 },
	};
	const PARAM_LABELS = { threshold: "門檻", cap: "上限", constant: "常數 K", base: "基準", half: "半值", floor: "保底" };

	function curveParamFields(file, path, ranges) {
		const def = get(file, path) || {};
		return (F.CURVE_PARAMS[def.type] || []).map((p) =>
			numberField(file, path.concat([p]), PARAM_LABELS[p] || p, Object.assign({}, PARAM_RANGES[p], (ranges || {})[p]))
		);
	}

	// 不是資料的探針（只影響畫面）。
	function probe(label, opts, onInput) {
		const out = h("span", { class: "muted" });
		const slider = h("input", { type: "range", min: opts.min, max: opts.max, step: opts.step, value: opts.value });
		const show = () => (out.textContent = (opts.fmt || num)(Number(slider.value)));
		slider.addEventListener("input", () => {
			show();
			onInput(Number(slider.value));
		});
		show();
		const el = h("div", { class: "probe" }, h("div", { class: "row field" }, h("label", { text: label }), out), slider);
		el.setValue = (v) => {
			slider.value = v;
			show();
		};
		return el;
	}

	// ==== 圖表（SVG）====

	function niceTicks(lo, hi, count) {
		const span = hi - lo || 1;
		const raw = span / count;
		const mag = Math.pow(10, Math.floor(Math.log10(raw)));
		const step = [1, 2, 2.5, 5, 10].map((m) => m * mag).find((s) => span / s <= count) || mag * 10;
		const ticks = [];
		for (let v = Math.ceil(lo / step) * step; v <= hi + step * 1e-9; v += step) ticks.push(Number(v.toPrecision(12)));
		return ticks;
	}

	// opts：xMin、xMax、yMin、yMax、xLabel、yLabel、xFmt、yFmt、series [{name, color, fn, dashed}]、
	// anchors [{x, y, ok, label}]、probe（x）。
	function lineChart(host, opts) {
		const W = 760;
		const H = 340;
		const m = { l: 60, r: opts.endLabels ? 64 : 24, t: 14, b: 44 };
		const sx = (x) => m.l + ((x - opts.xMin) / (opts.xMax - opts.xMin)) * (W - m.l - m.r);
		const sy = (y) => H - m.b - ((Math.max(opts.yMin, Math.min(opts.yMax, y)) - opts.yMin) / (opts.yMax - opts.yMin)) * (H - m.t - m.b);
		const xFmt = opts.xFmt || num;
		const yFmt = opts.yFmt || num;
		let svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(opts.yLabel)} 對 ${esc(opts.xLabel)}">`;
		for (const t of niceTicks(opts.yMin, opts.yMax, 5)) {
			svg += `<line x1="${m.l}" x2="${W - m.r}" y1="${sy(t)}" y2="${sy(t)}" stroke="var(--grid)"/>`;
			svg += `<text x="${m.l - 8}" y="${sy(t) + 4}" text-anchor="end">${esc(yFmt(t))}</text>`;
		}
		for (const t of niceTicks(opts.xMin, opts.xMax, 8)) {
			svg += `<line x1="${sx(t)}" x2="${sx(t)}" y1="${H - m.b}" y2="${H - m.b + 4}" stroke="var(--ref)"/>`;
			svg += `<text x="${sx(t)}" y="${H - m.b + 18}" text-anchor="middle">${esc(xFmt(t))}</text>`;
		}
		svg += `<line x1="${m.l}" x2="${W - m.r}" y1="${H - m.b}" y2="${H - m.b}" stroke="var(--ref)"/>`;
		svg += `<text x="${(m.l + W - m.r) / 2}" y="${H - 6}" text-anchor="middle">${esc(opts.xLabel)}</text>`;
		svg += `<text x="14" y="${(m.t + H - m.b) / 2}" text-anchor="middle" transform="rotate(-90 14 ${(m.t + H - m.b) / 2})">${esc(opts.yLabel)}</text>`;
		const samples = 240;
		// 超出 y 範圍的線段不畫（夾在邊界會畫出假的水平線）。
		const ends = [];
		for (const s of opts.series) {
			let d = "";
			let pen = false;
			for (let i = 0; i <= samples; i++) {
				const x = opts.xMin + ((opts.xMax - opts.xMin) * i) / samples;
				const y = s.fn(x);
				if (!Number.isFinite(y) || y > opts.yMax + 1e-9 || y < opts.yMin - 1e-9) {
					pen = false;
					continue;
				}
				d += (pen ? "L" : "M") + sx(x).toFixed(1) + "," + sy(y).toFixed(1);
				pen = true;
			}
			const color = s.dashed ? "var(--ref)" : s.color;
			svg += `<path d="${d}" fill="none" stroke="${color}" stroke-width="2" stroke-linejoin="round"${s.dashed ? ' stroke-dasharray="6 5"' : ""}/>`;
			const yEnd = s.fn(opts.xMax);
			if (opts.endLabels && !s.dashed && Number.isFinite(yEnd)) ends.push({ name: s.name, y: sy(yEnd) });
		}
		// 線尾的名稱：依高度排好，間距至少 15，避免疊字。
		ends.sort((a, b) => a.y - b.y);
		for (let i = 1; i < ends.length; i++) ends[i].y = Math.max(ends[i].y, ends[i - 1].y + 15);
		for (const e of ends) svg += `<text x="${W - m.r + 6}" y="${e.y + 4}">${esc(e.name)}</text>`;
		if (opts.probe !== undefined) {
			svg += `<line x1="${sx(opts.probe)}" x2="${sx(opts.probe)}" y1="${m.t}" y2="${H - m.b}" stroke="var(--text-2)" stroke-dasharray="2 3"/>`;
			for (const s of opts.series) {
				if (s.dashed) continue;
				const y = s.fn(opts.probe);
				if (Number.isFinite(y)) svg += `<circle cx="${sx(opts.probe)}" cy="${sy(y)}" r="4.5" fill="${s.color}" stroke="var(--surface)" stroke-width="2"/>`;
			}
		}
		// 同一個位置的錨點合併成一個標記（例如射程與移速的參數相同）。
		const merged = new Map();
		for (const a of opts.anchors || []) {
			const key = `${sx(a.x).toFixed(0)},${sy(a.y).toFixed(0)}`;
			const prev = merged.get(key);
			if (prev) {
				prev.ok = prev.ok && a.ok;
				prev.label += "／" + a.label;
			} else merged.set(key, { x: a.x, y: a.y, ok: a.ok, label: a.label });
		}
		for (const a of merged.values()) {
			const color = a.ok ? "var(--good-mark)" : "var(--bad-mark)";
			svg += `<circle cx="${sx(a.x)}" cy="${sy(a.y)}" r="6" fill="none" stroke="${color}" stroke-width="2.5"/>`;
			// 靠右的錨點把字放在左邊，免得超出圖框。
			const right = sx(a.x) > W * 0.65;
			svg += `<text x="${sx(a.x) + (right ? -9 : 9)}" y="${sy(a.y) - 8}" text-anchor="${right ? "end" : "start"}" style="fill:${color};font-weight:600">${a.ok ? "✓" : "✗"} ${esc(a.label)}</text>`;
		}
		svg += `<rect class="hit" x="${m.l}" y="${m.t}" width="${W - m.l - m.r}" height="${H - m.t - m.b}" fill="transparent"/>`;
		svg += "</svg>";
		host.classList.add("chart");
		host.innerHTML = svg + '<div class="tip"></div>';
		const tip = host.querySelector(".tip");
		const svgEl = host.querySelector("svg");
		host.querySelector(".hit").addEventListener("mousemove", (ev) => {
			const box = svgEl.getBoundingClientRect();
			const px = ((ev.clientX - box.left) / box.width) * W;
			const x = opts.xMin + ((px - m.l) / (W - m.l - m.r)) * (opts.xMax - opts.xMin);
			const rows = opts.series.map((s) => `<div><span class="swatch${s.dashed ? " dash" : ""}" style="background:${s.color}"></span> ${esc(s.name)}：<b>${esc(yFmt(s.fn(x)))}</b></div>`);
			tip.innerHTML = `<div>${esc(opts.xLabel)} = <b>${esc(xFmt(x))}</b></div>` + rows.join("");
			tip.style.display = "block";
			const left = ev.clientX - host.getBoundingClientRect().left;
			tip.style.left = Math.min(left + 14, host.clientWidth - tip.offsetWidth - 4) + "px";
			tip.style.top = ev.clientY - host.getBoundingClientRect().top + 14 + "px";
		});
		host.querySelector(".hit").addEventListener("mouseleave", () => (tip.style.display = "none"));
	}

	function legend(series) {
		return h("div", { class: "legend" }, series.map((s) => h("span", {}, h("span", { class: "swatch" + (s.dashed ? " dash" : ""), style: `background:${s.color}` }), s.name)));
	}

	function anchorTable(rows) {
		return h("table", {},
			h("tr", {}, h("th", { text: "錨點" }), h("th", { class: "num", text: "輸入" }), h("th", { class: "num", text: "應為" }), h("th", { class: "num", text: "現在" }), h("th", { text: "" })),
			rows.map((r) => h("tr", {}, h("td", { text: r.label }), h("td", { class: "num", text: r.input }), h("td", { class: "num", text: r.expected }), h("td", { class: "num", text: r.actual }), h("td", { class: r.ok ? "ok" : "bad", text: r.ok ? "✓ 符合" : "✗ 偏離" })))
		);
	}

	function anchorRows(curveKey, def, fmtIn, fmtOut) {
		const anchors = GOLDEN ? GOLDEN.anchors : null;
		if (!anchors) return [];
		return anchors.curve_anchors.filter((a) => a.curve === curveKey).map((a) => {
			const actual = F.applyCurve(def, a.input);
			const ok = Math.abs(actual - a.expected) <= Math.max(1e-9, anchors.relative_tolerance * Math.abs(a.expected));
			return { label: a.respones, x: a.input, y: a.expected, ok: ok, input: fmtIn(a.input), expected: fmtOut(a.expected), actual: fmtOut(actual) };
		});
	}

	// ==== 版面 ====

	function page(controls, body) {
		return h("div", { class: "page" }, h("div", {}, controls), h("div", {}, body));
	}
	function card(title, ...children) {
		return h("div", { class: "card" }, title ? h("h2", { text: title }) : null, children);
	}

	// ==== 曲線子頁 ====

	const COLORS = ["var(--series-1)", "var(--series-2)", "var(--series-3)"];

	function viewCooldown(main) {
		const file = locate("curves");
		const path = ["balance", "curves", "cooldown"];
		const local = { haste: 66.33, points: 0 };
		const chartHost = h("div");
		const readout = h("div");
		const formula = h("div", { class: "formula" });
		const anchorsHost = h("div");
		const controls = card("冷卻（急速 → 剩餘冷卻）",
			numberField(file, path.concat(["base"]), "急速基準", { min: 10, max: 300, step: 1 }),
			selectField(file, path.concat(["card_points"]), "冷卻卡的點數", [
				{ value: "haste_pool", label: "haste_pool（併入急速）" },
				{ value: "separate", label: "separate（舊的獨立上限）" },
			]),
			get(file, path.concat(["card_points"])) === "separate" ? [
				numberField(file, path.concat(["separate_cap"]), "獨立上限", { min: 0, max: 1, step: 0.01 }),
				numberField(file, path.concat(["separate_half"]), "半值點數", { min: 0, max: 100, step: 1 }),
			] : null,
			probe("急速（探針）", { min: 0, max: 400, step: 0.5, value: local.haste }, (v) => {
				local.haste = v;
				update();
			}),
			probe("這個技能的冷卻點數（探針）", { min: 0, max: 120, step: 1, value: local.points }, (v) => {
				local.points = v;
				update();
			})
		);
		const legendEl = h("div");
		main.append(page(controls, [card("剩餘冷卻比例", legendEl, chartHost, formula), card("錨點與讀數", anchorsHost, readout)]));
		function remaining(cd, haste, points) {
			if (cd.card_points === "separate") return F.cooldownMultiplier(haste, cd.base) * (1 - F.cooldownReductionRatio(points, cd.separate_cap, cd.separate_half));
			return F.applyCurve(cd, haste + points);
		}
		function update() {
			const cd = balance().curves.cooldown;
			const series = [{ name: "剩餘冷卻（冷卻點數 0）", color: COLORS[0], fn: (x) => remaining(cd, x, 0) }];
			if (local.points > 0) series.push({ name: `剩餘冷卻（冷卻點數 ${local.points}）`, color: COLORS[1], fn: (x) => remaining(cd, x, local.points) });
			series.push({ name: "對照：每點 1% 線性縮減", dashed: true, fn: (x) => Math.max(0, 1 - x / 100) });
			const rows = anchorRows("cooldown", cd, (x) => num(x), (y) => pct(y, 1));
			const agi = GOLDEN ? GOLDEN.anchors.agi_cooldown : null;
			if (agi) {
				const actual = F.applyCurve(cd, agi.haste);
				rows.push({ label: agi.respones, x: agi.haste, y: agi.remaining, ok: Math.abs(actual - agi.remaining) <= 0.005 * agi.remaining, input: `急速 ${agi.haste}`, expected: pct(agi.remaining), actual: pct(actual) });
			}
			legendEl.replaceChildren(legend(series));
			lineChart(chartHost, { xMin: 0, xMax: 400, yMin: 0, yMax: 1, xLabel: "急速（點）", yLabel: "剩餘冷卻", yFmt: (y) => pct(y, 0), series: series, anchors: rows, probe: local.haste });
			formula.textContent = cd.card_points === "separate"
				? `剩餘 = ${cd.base} / (${cd.base} + 急速) × (1 − ${cd.separate_cap} × 點數 / (點數 + ${cd.separate_half}))`
				: `剩餘 = 1 / (1 + (急速 + 冷卻點數) / ${cd.base})`;
			anchorsHost.replaceChildren(anchorTable(rows));
			const hasteFormula = (balance().attribute_formulas || {}).haste;
			let agiText = "";
			try {
				const haste99 = F.evaluateFormula(hasteFormula, F.ATTRIBUTE_NAMES.concat(["bonus"]), [0, 99, 0, 0, 0, 0, 0]);
				agiText = `99 AGI → 急速 ${num(haste99)}（算式 haste）→ 剩 ${pct(remaining(cd, haste99, 0))}`;
			} catch (e) {
				agiText = `haste 算式錯誤：${e.message}`;
			}
			readout.replaceChildren(
				h("p", {}, `探針：急速 ${num(local.haste)} + 冷卻點數 ${local.points} → 剩 `, h("b", { text: pct(remaining(cd, local.haste, local.points)) }), `（冷卻縮減 ${pct(1 - remaining(cd, local.haste, local.points))}）`),
				h("p", { class: "muted", text: agiText })
			);
		}
		return update;
	}

	function viewScale(main) {
		const file = locate("curves");
		const keys = [
			{ key: "area", label: "範圍", anchor: "area" },
			{ key: "attack_range", label: "射程", anchor: "attack_range" },
			{ key: "move_speed", label: "移動速度", anchor: "move_speed" },
		];
		const local = { x: 1.33 };
		const chartHost = h("div");
		const legendEl = h("div");
		const formulas = h("div");
		const anchorsHost = h("div");
		const readout = h("div");
		const controls = keys.map((k) => {
			const path = ["balance", "curves", k.key];
			return card(k.label, curveTypeField(file, path, "種類", ["linear", "soft_cap", "hyperbolic"]), curveParamFields(file, path, { threshold: { max: 4 }, cap: { max: 6 } }));
		});
		controls.push(card("", probe("加成（探針）", { min: 0, max: 4, step: 0.01, value: local.x, fmt: (v) => "+" + pct(v, 0) }, (v) => {
			local.x = v;
			update();
		})));
		main.append(page(controls, [card("加成 → 實際加成（所有來源加總後過一次曲線）", legendEl, chartHost, formulas), card("錨點與讀數", anchorsHost, readout)]));
		function update() {
			const curves = balance().curves;
			const series = keys.map((k, i) => ({ name: k.label, color: COLORS[i], fn: (x) => F.applyCurve(curves[k.key], x) }));
			series.push({ name: "對照：不遞減", dashed: true, fn: (x) => x });
			let rows = [];
			let marks = [];
			keys.forEach((k) => {
				const part = anchorRows(k.anchor, curves[k.key], (x) => "+" + pct(x, 0), (y) => "+" + pct(y, 1));
				rows = rows.concat(part);
				marks = marks.concat(part.map((r) => Object.assign({}, r, { label: k.label })));
			});
			const same = [];
			for (let i = 0; i < keys.length; i++) for (let j = i + 1; j < keys.length; j++) {
				if (JSON.stringify(curves[keys[i].key]) === JSON.stringify(curves[keys[j].key])) same.push(`${keys[i].label}與${keys[j].label}`);
			}
			legendEl.replaceChildren(legend(series), ...(same.length ? [h("div", { class: "muted", text: `${same.join("、")}的曲線相同，線重疊在一起。` })] : []));
			lineChart(chartHost, { xMin: 0, xMax: 4, yMin: 0, yMax: 2.5, xLabel: "加成合計", yLabel: "實際加成", xFmt: (x) => "+" + pct(x, 0), yFmt: (y) => "+" + pct(y, 0), series: series, anchors: marks, probe: local.x });
			formulas.replaceChildren(...keys.map((k) => h("div", { class: "formula", text: `${k.label}：${F.curveFormula(curves[k.key])}` })));
			anchorsHost.replaceChildren(anchorTable(rows));
			const marginal = (def, x) => F.applyCurve(def, x) - F.applyCurve(def, x - 0.01);
			readout.replaceChildren(h("table", {},
				h("tr", {}, h("th", { text: "" }), h("th", { class: "num", text: `+${pct(local.x, 0)} →` }), h("th", { class: "num", text: "這 1% 的邊際" }), h("th", { class: "num", text: "69%" }), h("th", { class: "num", text: "70%" }), h("th", { class: "num", text: "71%" })),
				keys.map((k) => h("tr", {}, h("td", { text: k.label }), h("td", { class: "num", text: "+" + pct(F.applyCurve(curves[k.key], local.x), 1) }), h("td", { class: "num", text: pct(marginal(curves[k.key], local.x), 2) }),
					[0.69, 0.7, 0.71].map((x) => h("td", { class: "num", text: pct(marginal(curves[k.key], x), 3) }))))
			), h("p", { class: "muted", text: "邊際 = f(x) − f(x − 1%)。soft_cap 在門檻前每 1% 都是 1%，門檻後逐漸變小（連續、沒有跳階）。負值（緩速）不過曲線。" }));
		}
		return update;
	}

	function viewDef(main) {
		const file = locate("curves");
		const path = ["balance", "curves", "def"];
		const local = { x: 67 };
		const chartHost = h("div");
		const legendEl = h("div");
		const formula = h("div", { class: "formula" });
		const anchorsHost = h("div");
		const controls = card("DEF → 減傷%", curveParamFields(file, path, { constant: { max: 300 } }), probe("DEF（探針）", { min: 0, max: 300, step: 1, value: local.x }, (v) => {
			local.x = v;
			update();
		}));
		main.append(page(controls, [card("裝備 DEF%", legendEl, chartHost, formula), card("錨點", anchorsHost)]));
		function update() {
			const def = balance().curves.def;
			const series = [{ name: "DEF%", color: COLORS[0], fn: (x) => F.applyCurve(def, x) }, { name: "對照：1 DEF = 1%", dashed: true, fn: (x) => Math.min(1, x / 100) }];
			const rows = anchorRows("def", def, (x) => num(x, 0), (y) => pct(y, 1));
			legendEl.replaceChildren(legend(series));
			lineChart(chartHost, { xMin: 0, xMax: 300, yMin: 0, yMax: 1, xLabel: "DEF", yLabel: "減傷", yFmt: (y) => pct(y, 0), series: series, anchors: rows, probe: local.x });
			formula.textContent = `${F.curveFormula(def)}　探針：DEF ${local.x} → ${pct(F.applyCurve(def, local.x))}`;
			anchorsHost.replaceChildren(anchorTable(rows));
		}
		return update;
	}

	const QUALITY_KEYS = ["QUALITY_COMMON", "QUALITY_UNCOMMON", "QUALITY_RARE", "QUALITY_EPIC", "QUALITY_LEGENDARY"];
	const QUALITY_COLORS = ["var(--q0)", "var(--q1)", "var(--q2)", "var(--q3)", "var(--q4)"];
	const qualityName = (i) => tr(QUALITY_KEYS[i], "品質 " + i);

	function qualityBar(label, percents) {
		return h("div", { class: "qrow" }, h("span", { text: label }), h("div", { class: "qbar" }, percents.map((p, i) => p <= 0 ? null :
			h("div", { style: `width:${p}%;background:${QUALITY_COLORS[i]};${i < 2 ? "color:#0e2a4d" : ""}`, title: `${qualityName(i)} ${p.toFixed(2)}%`, text: p >= 6 ? `${p.toFixed(1)}%` : "" }))));
	}

	function viewDiscovery(main) {
		const file = locate("quality");
		const path = ["balance", "quality"];
		const lootFile = locate("loot");
		const curvesFile = locate("curves");
		const local = { d: 1.0 };
		const bars = h("div");
		const cardHost = h("div");
		const chartHost = h("div");
		const legendEl = h("div");
		const anchorsHost = h("div");
		const model = get(file, path.concat(["discovery_model"]));
		const controls = card("品質權重與發現率",
			selectField(file, path.concat(["discovery_model"]), "發現率模型", [{ value: "exponential", label: "exponential（指數）" }, { value: "shift", label: "shift（舊的移轉）" }]),
			[0, 1, 2, 3, 4].map((i) => numberField(file, path.concat(["quality_base", i]), `基礎權重・${qualityName(i)}`, { min: 0, max: 100, step: 0.1 })),
			model === "shift" ? [numberField(file, path.concat(["quality_shift_per_10pct"]), "每 10% 移走", { min: 0, max: 20, step: 0.1 }), [0, 1, 2, 3].map((i) => numberField(file, path.concat(["quality_shift_split", i]), `移轉比例・${qualityName(i + 1)}`, { min: 0, max: 5, step: 0.1 }))] : null,
			lootFile ? selectField(lootFile, ["balance", "loot", "min_quality_mode"], "頭目的最低品質", [{ value: "exclude", label: "exclude（低於最低品質歸 0）" }, { value: "clamp", label: "clamp（拉到最低品質）" }]) : null,
			curvesFile ? numberField(curvesFile, ["balance", "caps", "card_discovery"], "卡片：發現率最多算到（0 = 不設上限）", { min: 0, max: 5, step: 0.05 }) : null,
			probe("發現率（探針）", { min: 0, max: 3, step: 0.01, value: local.d, fmt: (v) => "+" + pct(v, 0) }, (v) => {
				local.d = v;
				update();
			})
		);
		main.append(page(controls, [card("五階機率（即時）", bars), card("卡片掉落機率（發現率的第二個作用）", cardHost), card("各品質機率 vs 發現率", legendEl, chartHost), card("錨點：發現率 +100%", anchorsHost)]));
		function update() {
			const q = balance().quality;
			const at = (d) => F.toPercent(F.qualityWeights(q, d));
			const exclude = (balance().loot || {}).min_quality_mode === "exclude";
			const bossRow = (minQ) => {
				const w = F.qualityWeights(q, local.d);
				if (exclude) return F.toPercent(F.withoutBelow(w, minQ));
				const p = F.toPercent(w);
				const moved = p.slice(0, minQ).reduce((a, b) => a + b, 0);
				return p.map((v, i) => (i < minQ ? 0 : i === minQ ? v + moved : v));
			};
			bars.replaceChildren(
				qualityBar("發現率 0", at(0)),
				qualityBar(`發現率 +${pct(local.d, 0)}`, at(local.d)),
				qualityBar(`頭目（最低 ${qualityName(1)}）`, bossRow(1)),
				qualityBar(`災主（最低 ${qualityName(2)}）`, bossRow(2)),
				h("div", { class: "legend" }, [0, 1, 2, 3, 4].map((i) => h("span", {}, h("span", { class: "swatch block", style: `background:${QUALITY_COLORS[i]}` }), `${qualityName(i)} ${at(local.d)[i].toFixed(2)}%`)))
			);
			const cardRates = (balance().loot || {}).card_chance || {};
			const cardCap = Number((balance().caps || {}).card_discovery || 0);
			const rankNames = { normal: "一般怪", elite: "菁英", miniboss: "頭目", boss: "災主" };
			const fmtRate = (x) => (x * 100).toFixed(x < 0.001 ? 3 : 2) + "%";
			cardHost.replaceChildren(
				h("p", { class: "muted", text: `卡片機率 = 階級機率 × (1 + 戰利品加成) × (1 + min(發現率, ${cardCap > 0 ? "+" + pct(cardCap, 0) : "不設上限"}))；這裡的發現率是角色的（裝備、寵物、道具），不含滑桿。` }),
				h("table", {},
					h("tr", {}, h("th", { text: "階級" }), h("th", { text: "發現率 0" }), h("th", { text: `發現率 +${pct(local.d, 0)}` }), h("th", { text: `同上、滑桿全滿（+100%）` })),
					Object.keys(rankNames).map((rank) => {
						const base = Number(cardRates[rank] || 0);
						return h("tr", {}, h("td", { text: rankNames[rank] }), h("td", { text: fmtRate(F.cardDropChance(base, 0, 0, cardCap)) }), h("td", { text: fmtRate(F.cardDropChance(base, 0, local.d, cardCap)) }), h("td", { text: fmtRate(F.cardDropChance(base, 1, local.d, cardCap)) }));
					}))
			);
			const series = [0, 1, 2, 3, 4].map((i) => ({ name: qualityName(i), color: QUALITY_COLORS[i], fn: (d) => at(d)[i] / 100 }));
			legendEl.replaceChildren(legend(series));
			lineChart(chartHost, { xMin: 0, xMax: 3, yMin: 0, yMax: 0.6, xLabel: "發現率", yLabel: "機率", xFmt: (x) => "+" + pct(x, 0), yFmt: (y) => pct(y, 0), series: series, probe: local.d, endLabels: true });
			const a = GOLDEN ? GOLDEN.anchors.discovery : null;
			if (a) {
				const now = at(a.discovery);
				anchorsHost.replaceChildren(anchorTable(a.expected_percent.map((e, i) => ({ label: qualityName(i), input: "+100%", expected: e.toFixed(2) + "%", actual: now[i].toFixed(2) + "%", ok: Math.abs(now[i] - e) <= 0.01 + 0.005 * e }))));
			}
		}
		return update;
	}

	function viewExp(main) {
		const file = locate("curves");
		const path = ["balance", "curves", "exp_level"];
		const local = { x: 3 };
		const chartHost = h("div");
		const legendEl = h("div");
		const formula = h("div", { class: "formula" });
		const anchorsHost = h("div");
		const controls = card("經驗等級差（結算經驗）",
			boolField(file, path.concat(["enabled"]), "啟用"),
			curveParamFields(file, path, { base: { max: 1 } }),
			probe("Base 等級 − 怪物等級（探針）", { min: -5, max: 25, step: 1, value: local.x }, (v) => {
				local.x = v;
				update();
			})
		);
		main.append(page(controls, [card("結算經驗的倍率", legendEl, chartHost, formula), card("錨點", anchorsHost)]));
		function update() {
			const def = balance().curves.exp_level;
			const factor = (x) => (def.enabled ? F.applyCurve(def, x) : 1);
			const series = [{ name: def.enabled ? "經驗倍率" : "經驗倍率（關閉：全部 100%）", color: COLORS[0], fn: factor }, { name: "對照：不打折", dashed: true, fn: () => 1 }];
			const rows = anchorRows("exp_level", def, (x) => (x > 0 ? "+" : "") + x + " 級", (y) => pct(y, 1));
			legendEl.replaceChildren(legend(series));
			lineChart(chartHost, { xMin: -5, xMax: 25, yMin: 0, yMax: 1.05, xLabel: "Base 等級 − 怪物等級", yLabel: "結算經驗倍率", yFmt: (y) => pct(y, 0), series: series, anchors: rows, probe: local.x });
			formula.textContent = `${F.curveFormula(def)}　探針：${local.x} 級 → ${pct(factor(local.x), 2)}`;
			anchorsHost.replaceChildren(anchorTable(rows));
		}
		return update;
	}

	function viewAttribute(main) {
		const file = locate("curves");
		const path = ["balance", "curves", "attribute"];
		const local = { allocated: 60, bonus: 10 };
		const chartHost = h("div");
		const legendEl = h("div");
		const formula = h("div", { class: "formula" });
		const readout = h("div");
		const controls = card("素質的有效點數",
			curveTypeField(file, path, "種類", ["linear", "soft_cap", "hyperbolic"]),
			curveParamFields(file, path, { threshold: { max: 150, step: 1 }, cap: { max: 300, step: 1 } }),
			selectField(file, path.concat(["source"]), "曲線套在", [{ value: "total", label: "total（配點 + 加成一起）" }, { value: "allocated", label: "allocated（只套配點，加成不遞減）" }]),
			probe("加成（探針，裝備／卡片等）", { min: 0, max: 100, step: 1, value: local.bonus }, (v) => {
				local.bonus = v;
				update();
			}),
			probe("配點（探針）", { min: 0, max: 200, step: 1, value: local.allocated }, (v) => {
				local.allocated = v;
				update();
			})
		);
		main.append(page(controls, [card("配點 → 有效點數", legendEl, chartHost, formula), card("連續性（每 1 點的邊際）", readout)]));
		function update() {
			const curve = balance().curves.attribute;
			const series = [{ name: `有效點數（加成 ${local.bonus}）`, color: COLORS[0], fn: (x) => F.effectiveAttribute(curve, x, local.bonus) }, { name: "對照：不遞減", dashed: true, fn: (x) => x + local.bonus }];
			legendEl.replaceChildren(legend(series));
			lineChart(chartHost, { xMin: 0, xMax: 200, yMin: 0, yMax: 300, xLabel: "配點", yLabel: "有效點數", series: series, probe: local.allocated });
			formula.textContent = `${F.curveFormula(curve)}（source = ${curve.source || "total"}）　探針：配點 ${local.allocated} + 加成 ${local.bonus} → 有效 ${num(F.effectiveAttribute(curve, local.allocated, local.bonus))}`;
			const points = GOLDEN ? GOLDEN.anchors.continuity.attribute_points : [49, 50, 51, 100];
			const gain = (x) => F.effectiveAttribute(curve, x, 0) - F.effectiveAttribute(curve, x - 1, 0);
			const gains = points.map(gain);
			const t = Number(curve.threshold);
			const linear = (curve.type || "linear") === "linear";
			const flatBefore = gains.every((g, i) => points[i] > t || Math.abs(g - 1) < 1e-9);
			const after = points.map((p, i) => ({ p, g: gains[i] })).filter((o) => o.p > t);
			const decreasing = after.every((o, i) => i === 0 || o.g < after[i - 1].g);
			readout.replaceChildren(
				h("table", {}, h("tr", {}, points.map((p) => h("th", { class: "num", text: `第 ${p} 點` }))), h("tr", {}, gains.map((g) => h("td", { class: "num", text: num(g, 4) })))),
				h("p", { class: linear || (flatBefore && decreasing) ? "ok" : "bad", text: linear ? "✓ linear：每點都是 1（不遞減）" : flatBefore && decreasing ? `✓ 門檻 ${t} 前每點 1、門檻後嚴格遞減` : "✗ 不符合「門檻前常數、門檻後遞減」" })
			);
		}
		return update;
	}

	// ==== 承傷計算機 ====

	const damageLocal = { hit: 80, armor: 4, reduction: 0.1, def: 20, evasion: 0.05 };

	function viewDamage(main) {
		const file = locate("caps");
		const capsPath = ["balance", "caps"];
		const result = h("div");
		const chartHost = h("div");
		const legendEl = h("div");
		const probes = {};
		const mk = (key, label, opts) => (probes[key] = probe(label, Object.assign({ value: damageLocal[key] }, opts), (v) => {
			damageLocal[key] = v;
			update();
		}));
		const controls = [
			card("輸入",
				mk("hit", "怪物打擊", { min: 0, max: 500, step: 1 }),
				mk("armor", "護甲（固定減免）", { min: 0, max: 100, step: 1 }),
				mk("reduction", "百分比減傷", { min: 0, max: 1, step: 0.01, fmt: (v) => pct(v, 0) }),
				mk("def", "DEF", { min: 0, max: 300, step: 1 }),
				mk("evasion", "迴避（素質與加成算出的）", { min: 0, max: 1, step: 0.01, fmt: (v) => pct(v, 0) }),
				h("div", { style: "margin-top:10px" }, h("button", { text: "套用錨點（80／4／10%／20／5%）", onclick: () => {
					const a = GOLDEN ? GOLDEN.anchors.damage_taken : { hit: 80, armor: 4, reduction: 0.1, def: 20, evasion: 0.05 };
					for (const key of ["hit", "armor", "reduction", "def", "evasion"]) {
						damageLocal[key] = a[key];
						probes[key].setValue(a[key]);
					}
					update();
				} }))
			),
			card("上限（資料）",
				numberField(file, capsPath.concat(["damage_reduction"]), "百分比減傷上限", { min: 0, max: 1, step: 0.01 }),
				numberField(file, capsPath.concat(["min_damage_taken"]), "最低承傷", { min: 0, max: 10, step: 1 }),
				selectField(file, capsPath.concat(["damage_rounding"]), "取整", [{ value: "round", label: "round（四捨五入）" }, { value: "none", label: "none（不取整）" }]),
				numberField(file, capsPath.concat(["evasion"]), "迴避上限", { min: 0, max: 1, step: 0.01 })
			),
		];
		main.append(page(controls, [card("結果", result), card("每下承傷 vs DEF（目前的打擊與減免）", legendEl, chartHost)]));
		function hitAt(b, def) {
			const caps = b.caps;
			const defPct = F.applyCurve(b.curves.def, def);
			return F.damageTaken(damageLocal.hit, damageLocal.armor, damageLocal.reduction, defPct, caps.damage_reduction > 0 ? caps.damage_reduction : 1, caps.min_damage_taken || 0, caps.damage_rounding || "none");
		}
		function update() {
			const b = balance();
			const caps = b.caps;
			const defPct = F.applyCurve(b.curves.def, damageLocal.def);
			const evasion = F.capClamp(caps, "evasion", damageLocal.evasion);
			const hit = hitAt(b, damageLocal.def);
			const average = F.averageDamageTaken(hit, evasion);
			const capped = Math.min(Math.max(damageLocal.reduction, 0), caps.damage_reduction > 0 ? caps.damage_reduction : 1);
			const a = GOLDEN ? GOLDEN.anchors.damage_taken : null;
			const isAnchor = a && ["hit", "armor", "reduction", "def", "evasion"].every((k) => Math.abs(damageLocal[k] - a[k]) < 1e-9);
			result.replaceChildren(
				h("table", {},
					h("tr", {}, h("td", { text: "打擊 − 護甲" }), h("td", { class: "num", text: num(damageLocal.hit - damageLocal.armor) })),
					h("tr", {}, h("td", { text: "× (1 − 百分比減傷)" }), h("td", { class: "num", text: `${pct(capped, 0)}${capped < damageLocal.reduction ? "（夾在上限）" : ""}` })),
					h("tr", {}, h("td", { text: "× (1 − DEF%)" }), h("td", { class: "num", text: pct(defPct) })),
					h("tr", {}, h("td", { text: `取整（${caps.damage_rounding || "none"}）、最低 ${caps.min_damage_taken}` }), h("td", { class: "num" }, h("b", { text: `每次命中 ${num(hit)}` }))),
					h("tr", {}, h("td", { text: `計入迴避 ${pct(evasion)}${evasion < damageLocal.evasion ? "（夾在上限）" : ""}` }), h("td", { class: "num" }, h("b", { text: `平均 ${num(average)}` })))
				),
				isAnchor ? h("p", { class: Math.abs(hit - a.expected_hit) < 1e-9 && Math.abs(average - a.expected_average) <= a.absolute_tolerance ? "ok" : "bad", text: `錨點：單擊 ${a.expected_hit}、平均 ${a.expected_average}（${a.respones}）→ 現在 ${num(hit)}／${num(average)}` }) : h("p", { class: "muted", text: "按「套用錨點」對照 respones 的承傷錨點。" })
			);
			const series = [{ name: "每次命中", color: COLORS[0], fn: (d) => hitAt(b, d) }, { name: "計入迴避的平均", color: COLORS[1], fn: (d) => F.averageDamageTaken(hitAt(b, d), evasion) }, { name: "對照：沒有 DEF", dashed: true, fn: () => hitAt(b, 0) }];
			legendEl.replaceChildren(legend(series));
			lineChart(chartHost, { xMin: 0, xMax: 300, yMin: 0, yMax: Math.max(1, hitAt(b, 0) * 1.1), xLabel: "DEF", yLabel: "承傷", series: series, probe: damageLocal.def });
		}
		return update;
	}

	// ==== 素質與跨職模擬器 ====

	const statsLocal = { classFile: null, weapon: null, allocated: null, bonus: { str: 0, agi: 0, vit: 0, int: 0, dex: 0, luk: 0 }, baseLevel: 1, runLevel: 1, equipmentAtk: 35, equipmentMatk: 0, atkPct: 0, matkPct: 0, hasteBonus: 0, cooldownPoints: 0, baseCast: 1.0 };
	const ATTR_LABELS = { str: "STR", agi: "AGI", vit: "VIT", int: "INT", dex: "DEX", luk: "LUK" };

	function viewStats(main) {
		const classFiles = Object.keys(S.files).filter((f) => S.files[f].json.class && S.files[f].json.class.id).sort((a, b) => Number(S.files[a].json.order || 0) - Number(S.files[b].json.order || 0));
		if (!statsLocal.classFile || !S.files[statsLocal.classFile]) statsLocal.classFile = classFiles[0];
		const classData = () => effective(statsLocal.classFile).class;
		const weapons = Object.keys(balance().weapon_classes || {});
		if (!statsLocal.weapon || !weapons.includes(statsLocal.weapon)) statsLocal.weapon = classData().default_weapon || weapons[0];
		if (!statsLocal.allocated) statsLocal.allocated = Object.assign({}, classData().default_attributes || {});
		const result = h("div");
		const numInput = (obj, key, opts) => h("input", { type: "number", step: opts && opts.step ? opts.step : 1, value: obj[key], oninput: (ev) => {
			obj[key] = Number(ev.target.value) || 0;
			update();
		} });
		const classSelect = h("select", { onchange: () => {
			statsLocal.classFile = classSelect.value;
			statsLocal.allocated = Object.assign({}, classData().default_attributes || {});
			statsLocal.weapon = classData().default_weapon || statsLocal.weapon;
			rebuild();
		} }, classFiles.map((f) => h("option", { value: f, selected: f === statsLocal.classFile, text: effective(f).class.name || f })));
		const weaponSelect = h("select", { onchange: () => {
			statsLocal.weapon = weaponSelect.value;
			update();
		} }, weapons.map((w) => h("option", { value: w, selected: w === statsLocal.weapon, text: `${tr("WEAPON_CLASS_" + w.toUpperCase(), w)}（${balance().weapon_classes[w].attack_type}）` })));
		const row = (label, input) => h("div", { class: "row field" }, h("label", { text: label }), input);
		const attrs = h("div", { class: "attr-grid" }, h("b", { text: "" }), h("b", { class: "muted", text: "配點" }), h("b", { class: "muted", text: "加成" }), h("b", { class: "muted", text: "有效" }),
			F.ATTRIBUTE_IDS.map((id) => [h("span", { text: ATTR_LABELS[id] }), numInput(statsLocal.allocated, id), numInput(statsLocal.bonus, id), h("span", { class: "num muted", id: "eff-" + id })]));
		const formulaFile = locate("attribute_formulas");
		const formulaFields = Object.keys((balance().attribute_formulas || {})).filter((k) => k !== "_doc").map((k) => textField(formulaFile, ["balance", "attribute_formulas", k], k));
		const controls = [
			card("角色", row("職業", classSelect), row("武器類別", weaponSelect), row("Base 等級", numInput(statsLocal, "baseLevel")), row("本局等級", numInput(statsLocal, "runLevel")),
				row("裝備 ATK", numInput(statsLocal, "equipmentAtk")), row("裝備 MATK", numInput(statsLocal, "equipmentMatk")),
				row("ATK%（小數）", numInput(statsLocal, "atkPct", { step: 0.01 })), row("MATK%（小數）", numInput(statsLocal, "matkPct", { step: 0.01 })), row("急速加成", numInput(statsLocal, "hasteBonus")),
				row("技能的冷卻點數", numInput(statsLocal, "cooldownPoints")), row("技能的基礎詠唱（秒）", numInput(statsLocal, "baseCast", { step: 0.1 }))),
			card("素質", attrs, h("p", { class: "muted", text: "有效點數 = 素質曲線（曲線頁「素質遞減」）套在配點或配點 + 加成。換職業會換回該職業的推薦配點。" })),
		];
		main.append(page(controls, [card("角色數值", result), card("算式（attributes.json，直接在頁面求值；改了會記成改動）", h("details", {}, h("summary", { text: "展開算式" }), formulaFields))]));
		function update() {
			const b = balance();
			const sheet = F.characterSheet(b, Object.assign({}, statsLocal, { classData: classData(), weaponClass: statsLocal.weapon }));
			F.ATTRIBUTE_IDS.forEach((id, i) => {
				const el = document.getElementById("eff-" + id);
				if (el) el.textContent = num(sheet.effective[i]);
			});
			const line = (label, value, note) => h("tr", {}, h("td", { text: label }), h("td", { class: "num" }, h("b", { text: value })), h("td", { class: "muted", text: note || "" }));
			const capNote = (raw, capped, key) => (capped < raw ? `夾在上限 ${pct(b.caps[key], 0)}（原 ${pct(raw)}）` : "");
			result.replaceChildren(
				h("table", {},
					line("ATK", num(sheet.atk, 1), `算式 ${sheet.atkFormula}（武器類別 ${sheet.attackType}）`),
					line("MATK", num(sheet.matk, 1), "算式 matk"),
					line("急速", num(sheet.haste), "算式 haste"),
					line("技能冷卻剩餘", pct(sheet.cooldownRemaining), `急速 + 冷卻點數 ${statsLocal.cooldownPoints} 過冷卻曲線`),
					line("普攻間隔", num(sheet.attackInterval, 3) + " 秒", `武器基礎 ${sheet.weaponInterval} 秒`),
					line("迴避", pct(sheet.evasion), capNote(sheet.evasionRaw, sheet.evasion, "evasion")),
					line(
						"爆擊率",
						pct(sheet.critRate),
						`爆傷 ×${num(F.critDamageWithOverflow(sheet.critDamage, sheet.critRaw, sheet.critOverflowRatio), 3)}` +
							(sheet.critRaw > 1.0 ? `（面板 ${pct(sheet.critRaw)}，溢位 × ${sheet.critOverflowRatio} 加進爆傷）` : "")
					),
					line("二重詠唱", pct(sheet.doubleCast), ""),
					line("最大 HP", num(sheet.maxHp, 1), `職業 ${classData().base_hp} + ${classData().hp_per_base_level}／級；本局等級另乘`),
					line("自然回復", num(sheet.regen) + "／秒", ""),
					line("治療量倍率", "×" + num(sheet.healMultiplier, 3), ""),
					line("詠唱（單體／範圍）", `${num(sheet.castSingle, 3)}／${num(sheet.castArea, 3)} 秒`, "")
				),
				...(sheet.errors.length ? [h("div", { class: "notice bad", text: "算式錯誤：" + sheet.errors.join("；") })] : [])
			);
		}
		return update;
	}

	// ==== 總覽（類維基）====

	const STAT_NAMES = { discovery: "發現率", xp_gain: "經驗", silver_gain: "碎銀" };
	const RANK_NAMES = { normal: "一般", elite: "菁英", miniboss: "頭目", boss: "災主" };

	function table(headers, rows) {
		return h("table", {}, h("tr", {}, headers.map((x) => h("th", { class: x.num ? "num" : "", text: x.label || x }))), rows.map((r) => h("tr", {}, r.map((c, i) => h("td", { class: headers[i] && headers[i].num ? "num" : "", text: c })))));
	}

	// 附加能力的池：每條一列（池、行、詞條名、數值 ID、Tier 1 範圍、目標或職業限定）。
	function gearAffixRows() {
		const file = Object.keys(S.files).find((f) => S.files[f].json.pools && S.files[f].json.legendary_pool);
		if (!file) return { rows: [], lines: [] };
		const data = effective(file);
		const rows = [];
		const add = (group, line, entry) => {
			const format = tr("GEAR_AFFIX_" + String(entry.id).toUpperCase(), entry.id);
			const percent = format.includes("%%");
			const range = percent ? `${pct(entry.min)}～${pct(entry.max)}` : `${entry.min}～${entry.max}`;
			const name = format.replace(/\s*[+]?%[.0-9]*[df]%*/, "").replace("{element}", "某屬性").replace("{race}", "某種族");
			const limit = entry.target ? `擲${entry.target === "race" ? "種族" : "屬性"}` : (entry.classes || []).join("、");
			rows.push([group, line, name, (entry.stats || [entry.stat]).join("、"), range, limit]);
		};
		for (const group of Object.keys(data.pools || {})) (data.pools[group] || []).forEach((pool, i) => (pool || []).forEach((entry) => add(group, i + 1, entry)));
		for (const entry of data.legendary_pool || []) add("傳說池", 4, entry);
		return { rows: rows, lines: data.lines_by_quality || [] };
	}

	function viewOverview(main) {
		const b = balance();
		const capsFile = locate("caps");
		const caps = Object.keys(b.caps || {}).filter((k) => k !== "_doc").map((k) => [k, String(b.caps[k]), ((fieldSchema(capsFile, ["balance", "caps", k]) || {}).description || "")]);
		const levelFile = Object.keys(S.files).find((f) => S.files[f].json.tags && S.files[f].json.affixes);
		const lv = levelFile ? effective(levelFile) : { tags: {}, affixes: [] };
		const affixName = (id) => tr("AFFIX_" + id.toUpperCase(), id);
		const q = b.quality || {};
		const gear = b.gear || {};
		const qRows = [0, 1, 2, 3, 4].map((i) => [qualityName(i), num((q.quality_base || [])[i], 2), "×" + num(F.upgradeFactor(q, i), 3), "+" + F.integerUpgrade(q, i), "×" + num((gear.weapon_power_by_quality || [])[i], 3)]);
		const affixRows = gearAffixRows();
		const potionFile = Object.keys(S.files).find((f) => Array.isArray(S.files[f].json.potions));
		const potions = potionFile ? effective(potionFile).potions : [];
		const potionChance = (b.potion_drops || {}).chance || {};
		const godsFile = Object.keys(S.files).find((f) => Array.isArray(S.files[f].json.gods));
		const fortune = godsFile ? effective(godsFile).gods.filter((g) => g.kind === "fortune") : [];
		const classNames = {};
		for (const f of Object.keys(S.files)) {
			const c = S.files[f].json.class;
			if (c && c.id) classNames[c.id] = c.name || c.id;
		}
		const skills = Object.keys(S.files).filter((f) => f.startsWith("data/skills/")).map((f) => Object.assign({}, effective(f), { class: classNames[effective(f).class] || effective(f).class })).sort((x, y) => (x.class + x.id).localeCompare(y.class + y.id));
		const monsterFiles = Object.keys(S.files).filter((f) => f.startsWith("data/monsters/") && S.files[f].json.mobs);
		const monsters = [];
		for (const f of monsterFiles) {
			const json = effective(f);
			for (const group of ["mobs", "minibosses", "bosses"]) for (const m of json[group] || []) monsters.push([f.split("/").pop().replace(".json", ""), m.name || m.id, RANK_NAMES[m.rank || (group === "mobs" ? "normal" : group === "bosses" ? "boss" : "miniboss")] || m.rank, String(m.level === undefined ? "—" : m.level), num(Number(m.xp || 0), 2), num(Number(m.max_hp || 0), 0)]);
		}
		main.append(
			h("div", { class: "grid2" },
				card("硬上限（caps）", table(["鍵", { label: "值", num: true }, "說明"], caps)),
				card("五階品質",
					table(["品質", { label: "基礎權重", num: true }, { label: "強化倍率", num: true }, { label: "整數詞條", num: true }, { label: "武器倍率", num: true }], qRows),
					h("p", { class: "muted", text: `發現率模型 ${q.discovery_model}；傳說強化 ${q.legendary_upgrade_mode}（dual = 史詩 + 稀有）。` })),
				card("8 類技能的強化軸（tags）", table(["類型", "合法詞條"], Object.keys(lv.tags || {}).map((t) => [tr("TAG_" + t.toUpperCase(), t), (lv.tags[t] || []).map(affixName).join("、")]))),
				card("升級卡詞條", table(["詞條", "尺度", { label: "基礎", num: true }, "上限", "說明"], (lv.affixes || []).map((a) => [affixName(a.id), a.scale || "", a.base !== undefined ? String(a.base) : a.min !== undefined ? `${a.min}～${a.max}` : "依品質", a.cap ? `${a.cap} = ${(b.caps || {})[a.cap]}` : "", a.fixed_quality !== undefined ? `固定${qualityName(a.fixed_quality)}` : ""]))),
				card("限時藥水", table(["藥水", "加成", { label: "數值", num: true }, { label: "秒數", num: true }, "遞減"], potions.map((p) => [p.name, STAT_NAMES[p.stat] || p.stat, "+" + pct(p.value, 0), String(p.duration), p.diminish ? "是" : "否"])),
					h("p", { class: "muted", text: "掉落機率：" + Object.keys(potionChance).map((k) => `${RANK_NAMES[k] || k} ${pct(potionChance[k], 0)}`).join("、") })),
				card("雙效神祇", table(["神祇", "效果一", "效果二"], fortune.map((g) => [g.name, ...(g.affixes || []).map((a) => `${STAT_NAMES[a.stat] || a.stat} +${pct(a.min, 0)}～${pct(a.max, 0)}`)])))
			),
			card("裝備附加能力（affixes.json，SX-39）", table(["池", { label: "行", num: true }, "詞條", "數值", { label: "Tier 1", num: true }, "限定"], affixRows.rows),
				h("p", { class: "muted", text: `各品質的行數 ${JSON.stringify(affixRows.lines)}；同一個數值最多 ${gear.max_same_stat} 次，第 4 行（傳說池）不和前三行重複；盾牌沒有附加能力。` })),
			card("技能", table(["技能", "職業", "類型", "傷害", "射程", "屬性", "目標", { label: "倍率", num: true }, { label: "冷卻", num: true }], skills.map((s) => [s.name, s.class, tr("TAG_" + String(s.skill_type || "").toUpperCase(), s.skill_type), tr("SKILL_CATEGORY_" + String(s.damage_category || "").toUpperCase(), s.damage_category), tr("SKILL_RANGE_" + String(s.range_style || "").toUpperCase(), s.range_style), tr("SKILL_ELEMENT_" + String(s.element || "").toUpperCase(), s.element), tr("SKILL_TARGET_" + String(s.target_rule || "").toUpperCase(), s.target_rule), num(Number(s.base_multiplier || 0), 2), s.base_cooldown !== undefined ? s.base_cooldown + " 秒" : "—"]))),
			card("怪物", table(["地圖檔", "名稱", "階級", { label: "等級", num: true }, { label: "經驗", num: true }, { label: "HP", num: true }], monsters))
		);
		return null;
	}

	// ==== 調參與匯出 ====

	function patchedText(file) {
		const changes = [...S.changes.values()].filter((c) => c.file === file);
		return J.patch(S.files[file].raw, changes.map((c) => ({ path: c.path, value: c.value })));
	}

	function download(file) {
		const blob = new Blob([patchedText(file)], { type: "application/json" });
		const a = h("a", { href: URL.createObjectURL(blob), download: file.split("/").pop() });
		document.body.append(a);
		a.click();
		a.remove();
	}

	async function writeBack(files) {
		const dir = await window.showDirectoryPicker({ mode: "readwrite" });
		try {
			await dir.getDirectoryHandle("stats");
		} catch (e) {
			alert("請選專案的 data 資料夾（裡面要有 stats 資料夾）。");
			return;
		}
		for (const file of files) {
			const parts = file.replace(/^data\//, "").split("/");
			let handle = dir;
			for (const part of parts.slice(0, -1)) handle = await handle.getDirectoryHandle(part);
			const fileHandle = await handle.getFileHandle(parts[parts.length - 1]);
			const text = patchedText(file);
			const writable = await fileHandle.createWritable();
			await writable.write(text);
			await writable.close();
			S.files[file] = { raw: text, json: JSON.parse(text) };
			for (const key of [...S.changes.keys()]) if (S.changes.get(key).file === file) S.changes.delete(key);
		}
		S.version++;
		refreshHeader();
		rebuild();
		alert(`已寫回 ${files.length} 個檔。進遊戲前不必重產 wb_data.js；下次開工作台要看到新值，請重跑 build_workbench.gd 或按「讀取 data 資料夾」。`);
	}

	function diffLines(file) {
		const before = S.files[file].raw.split("\n");
		const after = patchedText(file).split("\n");
		const out = [];
		for (let i = 0; i < before.length; i++) {
			if (before[i] !== after[i]) out.push(h("div", {}, h("span", { class: "muted", text: `第 ${i + 1} 行\n` }), h("span", { class: "del", text: "- " + before[i].trim() + "\n" }), h("span", { class: "add", text: "+ " + after[i].trim() })));
		}
		return out;
	}

	function viewExport(main) {
		const byFile = new Map();
		for (const c of S.changes.values()) {
			if (!byFile.has(c.file)) byFile.set(c.file, []);
			byFile.get(c.file).push(c);
		}
		const files = [...byFile.keys()].sort();
		const canWrite = typeof window.showDirectoryPicker === "function";
		main.append(card("改動",
			files.length === 0 ? h("p", { class: "muted", text: "還沒有改動。在各分頁拖曳滑桿或改係數，改過的欄位會標黃，這裡列出變更清單。" }) : h("div", {},
				h("p", {}, `共 ${S.changes.size} 個值、${files.length} 個檔。匯出只替換改過的值，tab 縮排、_doc、鍵的順序、單行陣列都保留，不加 BOM。`),
				h("div", { class: "row", style: "display:flex;gap:8px;flex-wrap:wrap" },
					canWrite ? h("button", { class: "primary", text: "寫回 data 資料夾…", onclick: () => writeBack(files).catch((e) => alert("寫回失敗：" + e.message)) }) : null,
					h("button", { text: "全部下載", onclick: () => files.forEach(download) }),
					h("button", { text: "全部還原", onclick: () => {
						S.changes.clear();
						S.version++;
						refreshHeader();
						rebuild();
					} })
				),
				!canWrite ? h("p", { class: "muted", text: "這個瀏覽器不能直接寫檔：下載後覆蓋到 data/ 的同名檔。" }) : null
			)
		));
		for (const file of files) {
			let error = "";
			try {
				patchedText(file);
			} catch (e) {
				error = e.message;
			}
			main.append(card(file,
				h("table", {}, h("tr", {}, h("th", { text: "欄位" }), h("th", { class: "num", text: "原值" }), h("th", { class: "num", text: "新值" }), h("th", { text: "" })), byFile.get(file).map((c) => h("tr", {}, h("td", { text: c.path.join(".") }), h("td", { class: "num", text: JSON.stringify(c.original) }), h("td", { class: "num" }, h("b", { text: JSON.stringify(c.value) })), h("td", {}, h("button", { class: "reset", text: "還原", onclick: () => {
					set(c.file, c.path, c.original);
					rebuild();
				} }))))),
				error ? h("div", { class: "notice bad", text: error }) : h("div", { class: "diff" }, diffLines(file)),
				h("div", { style: "margin-top:8px" }, h("button", { text: "下載這個檔", onclick: () => download(file) }))
			));
		}
		const unknown = [...S.changes.values()].filter((c) => !fieldSchema(c.file, c.path));
		if (unknown.length) main.append(h("div", { class: "notice", text: "這些欄位沒有 schema（不受範圍檢查）：" + unknown.map((c) => c.path.join(".")).join("、") }));
		return null;
	}

	// ==== 公式一致性（瀏覽器裡也跑一次黃金向量）====

	function goldenCheck() {
		if (!GOLDEN) return { checks: 0, failures: ["找不到 wb_golden.js"] };
		const n = (x) => (x === "nan" ? NaN : x === "inf" ? Infinity : x === "-inf" ? -Infinity : x);
		const failures = [];
		let checks = 0;
		const close = (a, e, rel, label) => {
			checks++;
			e = n(e);
			if (Number.isNaN(e) ? Number.isNaN(a) : a === e || Math.abs(a - e) <= Math.max(1e-12, rel * Math.abs(e))) return;
			failures.push(label);
		};
		for (const c of GOLDEN.curves) c.inputs.forEach((x, k) => close(F.applyCurve(c.definition, n(x)), c.outputs[k], 1e-12, "curve " + c.definition.type));
		for (const c of GOLDEN.damage_taken) {
			if (c.args) close(F.damageTaken(...c.args), c.hit, 1e-12, "damage_taken");
			else close(F.averageDamageTaken(...c.average_args), c.average, 1e-12, "average_damage_taken");
		}
		for (const c of GOLDEN.quality) F.qualityWeights(c.config, n(c.discovery)).forEach((w, k) => close(w, c.weights[k], 1e-6, "quality"));
		for (const c of GOLDEN.upgrades) {
			close(F.upgradeFactor(c.config, c.quality), c.factor, 1e-9, "upgrade_factor");
			close(F.integerUpgrade(c.config, c.quality), c.integer, 0, "integer_upgrade");
		}
		for (const c of GOLDEN.cooldown) close(F.pooledCooldown(c.args[0], c.args[1], c.args[2], { type: "inverse", base: 100 }), c.pooled, 1e-12, "cooldown");
		for (const c of GOLDEN.effective_attributes) close(F.effectiveAttribute(c.curve, c.allocated, c.bonus), c.value, 1e-12, "effective_attribute");
		for (const c of GOLDEN.card_drop || []) close(F.cardDropChance(...c.args), c.value, 1e-12, "card_drop");
		for (const c of GOLDEN.formulas) {
			try {
				close(F.evaluateFormula(c.text, c.names, c.inputs), c.value, 1e-12, "formula " + c.text);
			} catch (e) {
				checks++;
				failures.push("formula " + c.text);
			}
		}
		return { checks: checks, failures: failures };
	}

	// ==== 路由與外框 ====

	const SUBS = [
		{ id: "cooldown", label: "冷卻", view: viewCooldown },
		{ id: "scale", label: "範圍・射程・移速", view: viewScale },
		{ id: "def", label: "DEF", view: viewDef },
		{ id: "discovery", label: "發現率", view: viewDiscovery },
		{ id: "exp", label: "經驗等級差", view: viewExp },
		{ id: "attribute", label: "素質遞減", view: viewAttribute },
	];
	const TABS = [
		{ id: "curves", label: "互動曲線" },
		{ id: "damage", label: "承傷計算機", view: viewDamage },
		{ id: "stats", label: "素質與跨職模擬器", view: viewStats },
		{ id: "overview", label: "總覽", view: viewOverview },
		{ id: "export", label: "調參與匯出", view: viewExport },
	];

	function route() {
		const hash = location.hash.replace(/^#/, "");
		const [where] = hash.split("&");
		const [tab, sub] = (where || "curves/cooldown").split("/");
		const t = TABS.find((x) => x.id === tab) || TABS[0];
		const s = SUBS.find((x) => x.id === sub) || SUBS[0];
		return { tab: t, sub: s };
	}

	function refreshHeader() {
		const tabs = document.getElementById("tabs");
		const r = route();
		tabs.replaceChildren(...TABS.map((t) => h("a", { href: "#" + (t.id === "curves" ? "curves/" + r.sub.id : t.id), class: t === r.tab ? "active" : "" }, t.label, t.id === "export" && S.changes.size ? h("span", { class: "badge", text: String(S.changes.size) }) : null)));
		document.getElementById("source").textContent = `資料：${S.source}（${Object.keys(S.files).length} 個檔）`;
	}

	function rebuild() {
		const main = document.getElementById("main");
		main.replaceChildren();
		refreshHeader();
		const r = route();
		if (S.loadErrors.length) main.append(h("div", { class: "notice bad", text: "讀取失敗：" + S.loadErrors.join("；") }));
		if (r.tab.id === "curves") {
			main.append(h("nav", { class: "subtabs" }, SUBS.map((s) => h("a", { href: "#curves/" + s.id, class: s === r.sub ? "active" : "", text: s.label }))));
			const body = h("div", { style: "margin-top:12px" });
			main.append(body);
			currentUpdate = r.sub.view(body);
		} else {
			currentUpdate = r.tab.view(main);
		}
		if (currentUpdate) currentUpdate();
	}

	async function loadFolder(fileList) {
		const map = {};
		let root = "";
		for (const file of fileList) {
			const parts = file.webkitRelativePath.split("/");
			const at = parts.indexOf("data");
			const rel = at >= 0 ? parts.slice(at).join("/") : "data/" + parts.slice(1).join("/");
			if (!rel.endsWith(".json") || rel.startsWith("data/strings/")) continue;
			root = parts[0];
			map[rel] = (await file.text()).replace(/\r\n/g, "\n");
		}
		if (!Object.keys(map).length) {
			alert("這個資料夾裡沒有 JSON。請選專案的 data 資料夾。");
			return;
		}
		loadFiles(map, `讀取的資料夾 ${root}`);
		rebuild();
	}

	function applyDemo() {
		if (!/(^|&)demo=1(&|$)/.test(location.hash.replace(/^#/, ""))) return;
		const curves = locate("curves");
		if (curves) {
			set(curves, ["balance", "curves", "def", "constant"], 90);
			set(curves, ["balance", "curves", "area", "threshold"], 0.8);
			set(curves, ["balance", "curves", "attribute", "type"], "soft_cap");
		}
		const quality = locate("quality");
		if (quality) set(quality, ["balance", "quality", "quality_base", 4], 2.0);
	}

	function init() {
		window.addEventListener("error", (ev) => {
			document.body.prepend(h("div", { class: "notice bad", text: `頁面錯誤：${ev.message}（${ev.filename}:${ev.lineno}）` }));
		});
		const theme = /(^|&)theme=(light|dark)(&|$)/.exec(location.hash.replace(/^#/, ""));
		if (theme) document.documentElement.dataset.theme = theme[2];
		loadSchemas();
		loadFiles(DATA.files || {}, "tools/workbench/wb_data.js");
		applyDemo();
		const lamp = document.getElementById("golden-lamp");
		const result = goldenCheck();
		lamp.className = "lamp " + (result.failures.length ? "bad" : "ok");
		lamp.textContent = result.failures.length ? `公式一致性：${result.failures.length} 項和 Godot 不同（${result.failures[0]}…）` : `公式一致性：和 Godot 一致（${result.checks} 項）`;
		lamp.title = "wb_formulas.js 和 Godot 算的黃金向量（wb_golden.js）比對；node tools/workbench/test_wb.js 是同一套檢查的完整版。";
		document.getElementById("load-folder").addEventListener("click", () => document.getElementById("folder-input").click());
		document.getElementById("folder-input").addEventListener("change", (ev) => loadFolder(ev.target.files).catch((e) => alert("讀取失敗：" + e.message)));
		window.addEventListener("hashchange", rebuild);
		rebuild();
	}

	init();
})();
