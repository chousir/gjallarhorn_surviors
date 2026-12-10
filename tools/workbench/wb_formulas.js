// 調參工作台的公式鏡像：和遊戲的 GDScript 一一對應，由 test_wb.js 拿 wb_golden.js（Godot 算的黃金向量）比對。
// - Curves.apply                → core/curves.gd
// - damageTaken、averageDamage  → core/formulas.gd 第 9 節
// - pooledCooldown、actualCooldown → core/formulas.gd 第 4 節
// - qualityWeights、withoutBelow、upgradeFactor、integerUpgrade → core/stats/quality_model.gd、formulas.gd 第 13 節
// - effectiveAttribute          → core/stats/effective_attributes.gd
// - cardDropChance              → core/formulas.gd 第 15 節（卡片機率的發現率加成）
// - elementDamageMultiplier     → core/formulas.gd 第 26 節（屬性相剋 × 對某種怪的加成）
// - attackWithPct               → core/formulas.gd 第 2 節（ATK／MATK 的百分比加成）
// - effectiveCritRate、critDamageWithOverflow → core/formulas.gd 第 7 節（溢位爆傷，M-51.1）
// - evaluateFormula             → core/stats/formula_set.gd（Godot Expression 的子集：整數與小數分開、
//                                 整數字面值相除是整數除法、min／max／clamp 回傳勝出的那個參數）
// - characterSheet              → core/stats/character_stats.gd（素質與跨職模擬器用）
// 改了上面任何一個 GDScript，就要改這裡，再跑 build_workbench.gd 與 node tools/workbench/test_wb.js。
// 一般的 <script> 載入時是全域 WbFormulas；node 用 require。
(function (root) {
	"use strict";

	const MAX_INPUT = 1.0e12;
	const ATTRIBUTE_NAMES = ["strength", "agility", "vitality", "intelligence", "dexterity", "luck"];
	const ATTRIBUTE_IDS = ["str", "agi", "vit", "int", "dex", "luk"];

	// Godot 的 MIN／MAX 巨集：(a < b) ? a : b，NaN 的行為和 Math.min 不同，所以不用 Math.min。
	function minf(a, b) {
		return a < b ? a : b;
	}
	function maxf(a, b) {
		return a > b ? a : b;
	}
	function clampf(v, lo, hi) {
		return v < lo ? lo : v > hi ? hi : v;
	}
	// Godot 的 round：0.5 遠離零。
	function roundAway(x) {
		return x < 0 ? -Math.floor(-x + 0.5) : Math.floor(x + 0.5);
	}

	// ==== 曲線（core/curves.gd）====

	const CURVE_TYPES = ["linear", "soft_cap", "hyperbolic", "ratio", "inverse", "saturating", "halving", "grace_linear"];
	// 每種曲線用到的參數（工作台只讓你切換到「參數都已在資料裡」的種類）。
	const CURVE_PARAMS = {
		linear: [],
		soft_cap: ["threshold", "cap"],
		hyperbolic: ["cap"],
		ratio: ["constant"],
		inverse: ["base"],
		saturating: ["cap", "half"],
		halving: ["base", "floor"],
		grace_linear: ["grace", "step", "floor"],
	};

	function param(def, key) {
		const value = def[key];
		return typeof value === "number" ? value : 0.0;
	}

	function softCap(x, threshold, cap) {
		if (x <= threshold) return x;
		if (cap <= threshold) return minf(x, cap);
		const room = cap - threshold;
		const over = x - threshold;
		return threshold + (room * over) / (room + over);
	}
	function hyperbolic(x, cap) {
		if (x <= 0.0 || cap <= 0.0) return x;
		return x / (1.0 + x / cap);
	}
	function ratio(x, constant) {
		if (x <= 0.0) return 0.0;
		if (constant <= 0.0) return 1.0;
		return x / (x + constant);
	}
	function inverse(x, base) {
		if (base <= 0.0) return 1.0;
		return 1.0 / (1.0 + maxf(0.0, x) / base);
	}
	function saturating(x, cap, half) {
		if (x <= 0.0 || cap <= 0.0) return 0.0;
		return (cap * x) / (x + maxf(0.0, half));
	}
	function halving(x, base, floorValue) {
		return maxf(floorValue, Math.pow(clampf(base, 0.0, 1.0), maxf(0.0, x)));
	}

	function graceLinear(x, grace, step, floorValue) {
		if (x <= grace) return 1.0;
		return maxf(floorValue, 1.0 - maxf(0.0, step) * (x - grace));
	}

	function applyCurve(def, x) {
		if (Number.isNaN(x)) return 0.0;
		const value = clampf(x, -MAX_INPUT, MAX_INPUT);
		const type = def && def.type !== undefined ? String(def.type) : "linear";
		switch (type) {
			case "linear":
				return value;
			case "soft_cap":
				return softCap(value, param(def, "threshold"), param(def, "cap"));
			case "hyperbolic":
				return hyperbolic(value, param(def, "cap"));
			case "ratio":
				return ratio(value, param(def, "constant"));
			case "inverse":
				return inverse(value, param(def, "base"));
			case "saturating":
				return saturating(value, param(def, "cap"), param(def, "half"));
			case "halving":
				return halving(value, param(def, "base"), param(def, "floor"));
			case "grace_linear":
				return graceLinear(value, param(def, "grace"), param(def, "step"), param(def, "floor"));
		}
		return value;
	}

	// 曲線的公式文字（頁面顯示用）。
	function curveFormula(def) {
		const p = (k) => fmt(param(def, k));
		switch (def.type) {
			case "linear":
				return "y = x（不遞減）";
			case "soft_cap":
				return `x ≤ ${p("threshold")}：y = x；x > ${p("threshold")}：y = ${p("threshold")} + (${p("cap")} − ${p("threshold")})(x − ${p("threshold")}) / ((${p("cap")} − ${p("threshold")}) + (x − ${p("threshold")}))`;
			case "hyperbolic":
				return `y = x / (1 + x / ${p("cap")})`;
			case "ratio":
				return `y = x / (x + ${p("constant")})`;
			case "inverse":
				return `剩餘比例 y = 1 / (1 + x / ${p("base")})`;
			case "saturating":
				return `y = ${p("cap")} × x / (x + ${p("half")})`;
			case "halving":
				return `y = max(${p("floor")}, ${p("base")}^max(0, x))`;
			case "grace_linear":
				return `x ≤ ${p("grace")}：y = 1；之後 y = max(${p("floor")}, 1 − ${p("step")} × (x − ${p("grace")}))`;
		}
		return "";
	}

	function fmt(x) {
		if (!Number.isFinite(x)) return String(x);
		return String(Number(x.toPrecision(6)));
	}

	// ==== 承傷（core/formulas.gd 第 9 節）====

	// 種族與屬性抗性在扣固定護甲之前（呼叫端已夾過各自的上限；沒給 = 0）。
	function damageTaken(raw, armor, reduction, defPct, reductionCap, minimum, rounding, raceResist = 0.0, elementResist = 0.0) {
		const capped = clampf(reduction, 0.0, reductionCap);
		const resisted = raw * (1.0 - clampf(raceResist, 0.0, 1.0)) * (1.0 - clampf(elementResist, 0.0, 1.0));
		let value = (resisted - armor) * (1.0 - capped) * (1.0 - clampf(defPct, 0.0, 1.0));
		if (rounding === "round") value = Math.floor(value + 0.5);
		return maxf(minimum, value);
	}
	function averageDamageTaken(hit, evasion) {
		return hit * (1.0 - clampf(evasion, 0.0, 1.0));
	}

	// ==== 冷卻（core/formulas.gd 第 4 節）====

	function cooldownMultiplier(haste, hasteBase) {
		return hasteBase / (hasteBase + haste);
	}
	function cooldownReductionRatio(points, cap, half) {
		if (points <= 0.0 || cap <= 0.0) return 0.0;
		return (cap * points) / (points + maxf(0.0, half));
	}
	function actualCooldown(baseCooldown, haste, hasteBase, points, cap, half) {
		return baseCooldown * cooldownMultiplier(haste, hasteBase) * (1.0 - cooldownReductionRatio(points, cap, half));
	}
	function pooledCooldown(baseCooldown, haste, points, curve) {
		return baseCooldown * applyCurve(curve, haste + points);
	}

	// ==== 品質（core/stats/quality_model.gd；權重是 PackedFloat32Array，所以每次存值都 fround）====

	function f32(list) {
		return Array.from(list || [], (v) => Math.fround(Number(v)));
	}

	function qualityWeightsShift(discovery, base, shiftPer10, split) {
		const weights = f32(base);
		const moved = minf(maxf(0.0, discovery) * 10.0 * shiftPer10, weights[0]);
		weights[0] = Math.fround(weights[0] - moved);
		let splitTotal = 0.0;
		for (const share of split) splitTotal += share;
		for (let i = 0; i < split.length; i++) {
			weights[i + 1] = Math.fround(weights[i + 1] + (moved * split[i]) / splitTotal);
		}
		return weights;
	}

	function qualityWeightsExponential(discovery, base) {
		const b = f32(base);
		const d = Number.isNaN(discovery) ? 0.0 : maxf(0.0, discovery);
		const growth = 1.0 + d / (1.0 + d);
		const weights = b.slice();
		let baseTotal = 0.0;
		let total = 0.0;
		for (let i = 0; i < weights.length; i++) {
			baseTotal += b[i];
			weights[i] = Math.fround(b[i] * Math.pow(growth, i));
			total += weights[i];
		}
		if (total <= 0.0) return weights;
		for (let i = 0; i < weights.length; i++) weights[i] = Math.fround(weights[i] * (baseTotal / total));
		return weights;
	}

	function qualityWeights(config, discovery) {
		const base = config.quality_base || [1.0];
		if (String(config.discovery_model || "shift") === "exponential") {
			return qualityWeightsExponential(discovery, base);
		}
		return qualityWeightsShift(
			discovery,
			base,
			Number(config.quality_shift_per_10pct || 0.0),
			f32(config.quality_shift_split || [])
		);
	}

	function withoutBelow(source, minQuality) {
		const result = source.slice();
		let remaining = 0.0;
		for (let i = 0; i < result.length; i++) {
			if (i < minQuality) result[i] = 0.0;
			else remaining += maxf(0.0, result[i]);
		}
		return remaining > 0.0 ? result : source;
	}

	// 權重 → 百分比（加總 100）。
	function toPercent(weights) {
		let total = 0.0;
		for (const w of weights) total += maxf(0.0, w);
		return weights.map((w) => (total > 0 ? (maxf(0.0, w) / total) * 100.0 : 0.0));
	}

	function byQuality(list, quality) {
		if (!Array.isArray(list) || list.length === 0 || quality < 0) return 0.0;
		return Number(list[Math.min(quality, list.length - 1)]);
	}
	function dualParts(config, quality, key) {
		if (quality < 4) return [];
		if (String(config.legendary_upgrade_mode || "none") !== "dual_epic_plus_rare") return [];
		const list = config[key] || [];
		return [byQuality(list, 3), byQuality(list, 2)];
	}
	function upgradeFactor(config, quality) {
		const parts = dualParts(config, quality, "upgrade_multipliers");
		if (parts.length) return Math.fround(parts[0]) + Math.fround(parts[1]);
		return byQuality(config.upgrade_multipliers || [], quality);
	}
	function integerUpgrade(config, quality) {
		const parts = dualParts(config, quality, "integer_upgrades").map(roundAway);
		if (parts.length) return roundAway(parts[0] + parts[1]);
		return roundAway(byQuality(config.integer_upgrades || [], quality));
	}

	// ==== 素質的有效點數（core/stats/effective_attributes.gd）====

	function isLinear(curve) {
		return String((curve && curve.type) || "linear") === "linear";
	}
	function effectiveAttribute(curve, allocated, bonus) {
		const total = allocated + bonus;
		if (isLinear(curve)) return total;
		if (String(curve.source || "total") === "allocated") {
			return applyCurve(curve, allocated) + (total - allocated);
		}
		return applyCurve(curve, total);
	}

	// ==== 算式（Godot Expression 的子集；core/stats/formula_set.gd）====
	// 值是 {v: 數字, i: 是不是整數}。輸入一律是小數（FormulaSet 先轉 float）；沒有小數點的字面值是整數。

	const INT = (v) => ({ v: v, i: true });
	const FLT = (v) => ({ v: v, i: false });

	function tokenize(text) {
		const tokens = [];
		let k = 0;
		while (k < text.length) {
			const c = text[k];
			if (/\s/.test(c)) {
				k++;
				continue;
			}
			if (/[0-9.]/.test(c)) {
				const m = /^(\d*\.?\d*)([eE][+-]?\d+)?/.exec(text.slice(k));
				const literal = m[0];
				if (literal === "." || literal === "") throw new Error(`無法解析的數字（第 ${k + 1} 字）`);
				const isFloat = literal.includes(".") || /[eE]/.test(literal);
				tokens.push({ t: "num", v: isFloat ? FLT(Number(literal)) : INT(Number(literal)) });
				k += literal.length;
				continue;
			}
			if (/[A-Za-z_]/.test(c)) {
				const m = /^[A-Za-z_][A-Za-z0-9_]*/.exec(text.slice(k));
				tokens.push({ t: "id", v: m[0] });
				k += m[0].length;
				continue;
			}
			if ("+-*/%(),".includes(c)) {
				tokens.push({ t: c });
				k++;
				continue;
			}
			throw new Error(`不支援的字元「${c}」（第 ${k + 1} 字）`);
		}
		tokens.push({ t: "end" });
		return tokens;
	}

	function parseFormula(text) {
		const tokens = tokenize(text);
		let pos = 0;
		const peek = () => tokens[pos];
		const take = (t) => {
			if (tokens[pos].t !== t) throw new Error(`這裡要「${t}」`);
			return tokens[pos++];
		};
		function primary() {
			const tok = tokens[pos++];
			if (tok.t === "num") return { k: "num", v: tok.v };
			if (tok.t === "-") return { k: "neg", a: primary() };
			if (tok.t === "+") return primary();
			if (tok.t === "(") {
				const e = expr();
				take(")");
				return e;
			}
			if (tok.t === "id") {
				if (peek().t === "(") {
					pos++;
					const args = [];
					if (peek().t !== ")") {
						args.push(expr());
						while (peek().t === ",") {
							pos++;
							args.push(expr());
						}
					}
					take(")");
					return { k: "call", name: tok.v, args: args };
				}
				return { k: "id", name: tok.v };
			}
			throw new Error("算式不完整");
		}
		function term() {
			let left = primary();
			while (["*", "/", "%"].includes(peek().t)) {
				const op = tokens[pos++].t;
				left = { k: "bin", op: op, a: left, b: primary() };
			}
			return left;
		}
		function expr() {
			let left = term();
			while (["+", "-"].includes(peek().t)) {
				const op = tokens[pos++].t;
				left = { k: "bin", op: op, a: left, b: term() };
			}
			return left;
		}
		const tree = expr();
		if (peek().t !== "end") throw new Error("算式後面有多餘的字");
		return tree;
	}

	function less(a, b) {
		return a.v < b.v;
	}

	const FUNCTIONS = {
		min: (args) => {
			needArgs(args, 2, Infinity, "min");
			let best = args[0];
			for (const a of args.slice(1)) if (less(a, best)) best = a;
			return best;
		},
		max: (args) => {
			needArgs(args, 2, Infinity, "max");
			let best = args[0];
			for (const a of args.slice(1)) if (less(best, a)) best = a;
			return best;
		},
		clamp: (args) => {
			needArgs(args, 3, 3, "clamp");
			let value = args[0];
			if (less(value, args[1])) value = args[1];
			if (less(args[2], value)) value = args[2];
			return value;
		},
		floor: (a) => keep(a, Math.floor),
		ceil: (a) => keep(a, Math.ceil),
		round: (a) => keep(a, roundAway),
		abs: (a) => keep(a, Math.abs),
		sign: (a) => keep(a, (x) => (x > 0 ? 1 : x < 0 ? -1 : 0)),
		floorf: (a) => one(a, Math.floor),
		ceilf: (a) => one(a, Math.ceil),
		roundf: (a) => one(a, roundAway),
		absf: (a) => one(a, Math.abs),
		signf: (a) => one(a, (x) => (x > 0 ? 1 : x < 0 ? -1 : 0)),
		sqrt: (a) => one(a, Math.sqrt),
		exp: (a) => one(a, Math.exp),
		log: (a) => one(a, Math.log),
		floori: (a) => oneInt(a, Math.floor),
		ceili: (a) => oneInt(a, Math.ceil),
		roundi: (a) => oneInt(a, roundAway),
		pow: (args) => two(args, Math.pow, "pow"),
		fmod: (args) => two(args, (x, y) => x % y, "fmod"),
		minf: (args) => two(args, minf, "minf"),
		maxf: (args) => two(args, maxf, "maxf"),
		clampf: (args) => {
			needArgs(args, 3, 3, "clampf");
			return FLT(clampf(args[0].v, args[1].v, args[2].v));
		},
	};
	const CONSTANTS = { PI: Math.PI, TAU: Math.PI * 2, INF: Infinity };

	function needArgs(args, lo, hi, name) {
		if (args.length < lo || args.length > hi) throw new Error(`${name} 的參數數量不對`);
	}
	function keep(args, fn) {
		needArgs(args, 1, 1, "函式");
		return { v: fn(args[0].v), i: args[0].i };
	}
	function one(args, fn) {
		needArgs(args, 1, 1, "函式");
		return FLT(fn(args[0].v));
	}
	function oneInt(args, fn) {
		needArgs(args, 1, 1, "函式");
		return INT(fn(args[0].v));
	}
	function two(args, fn, name) {
		needArgs(args, 2, 2, name);
		return FLT(fn(args[0].v, args[1].v));
	}

	function binary(op, a, b) {
		const ints = a.i && b.i;
		switch (op) {
			case "+":
				return { v: a.v + b.v, i: ints };
			case "-":
				return { v: a.v - b.v, i: ints };
			case "*":
				return { v: a.v * b.v, i: ints };
			case "/":
				if (ints) {
					if (b.v === 0) throw new Error("整數除以零");
					return INT(Math.trunc(a.v / b.v));
				}
				return FLT(a.v / b.v);
			case "%":
				if (!ints) throw new Error("% 只能用在整數（小數請用 fmod）");
				if (b.v === 0) throw new Error("整數除以零");
				return INT(a.v % b.v);
		}
		throw new Error(`不支援的運算子 ${op}`);
	}

	function evalTree(node, scope) {
		switch (node.k) {
			case "num":
				return node.v;
			case "neg": {
				const a = evalTree(node.a, scope);
				return { v: -a.v, i: a.i };
			}
			case "id":
				if (Object.prototype.hasOwnProperty.call(scope, node.name)) return FLT(Number(scope[node.name]));
				if (Object.prototype.hasOwnProperty.call(CONSTANTS, node.name)) return FLT(CONSTANTS[node.name]);
				throw new Error(`不認得的名稱 ${node.name}`);
			case "call": {
				const fn = FUNCTIONS[node.name];
				if (!fn) throw new Error(`不支援的函式 ${node.name}`);
				return fn(node.args.map((a) => evalTree(a, scope)));
			}
			case "bin":
				return binary(node.op, evalTree(node.a, scope), evalTree(node.b, scope));
		}
		throw new Error("算式錯誤");
	}

	const parsedCache = new Map();

	// names：輸入名（順序對應 inputs）；回傳數字。解析失敗、名稱不認得、結果不是有限數字都丟錯誤。
	function evaluateFormula(text, names, inputs) {
		if (/\sif\s/.test(` ${text} `)) throw new Error("不能用 if");
		let tree = parsedCache.get(text);
		if (!tree) {
			tree = parseFormula(text);
			parsedCache.set(text, tree);
		}
		const scope = {};
		names.forEach((name, k) => (scope[name] = Number(inputs[k])));
		const result = evalTree(tree, scope).v;
		if (!Number.isFinite(result)) throw new Error("結果不是有限數字");
		return result;
	}

	// ==== 角色數值（core/stats/character_stats.gd；給素質與跨職模擬器）====
	// options：classData（data/classes 的 class）、weaponClass、allocated／bonus（素質 ID → 點數）、
	// baseLevel、runLevel、equipmentAtk、equipmentMatk、atkPct、matkPct、hasteBonus、critBonus、doubleCastBonus、evasionBonus、
	// hpFlat、hpPct、castSpeed、baseCast、cooldownPoints、baseCooldown。balance：併好的平衡區段。
	const CHARACTER_INPUTS = {
		atk_melee: ["equipment_atk"],
		atk_ranged: ["equipment_atk"],
		matk: ["equipment_matk"],
		haste: ["bonus"],
		crit_rate: ["bonus"],
		double_cast_rate: ["bonus"],
		evasion_rate: ["bonus"],
		max_hp: ["class_base", "class_growth", "base_level", "flat_bonus", "hp_pct_bonus"],
		regen: ["bonus"],
		heal_multiplier: [],
		attack_interval: ["weapon_interval", "haste"],
		cast_time_single: ["base_cast", "cast_speed"],
		cast_time_area: ["base_cast", "cast_speed"],
	};

	// 卡片機率 = 階級機率 × (1 + 戰利品加成) × (1 + min(發現率, 上限))；上限 0 = 不設上限。
	function cardDropChance(base, lootBonus, discovery, discoveryCap) {
		let counted = maxf(0.0, discovery);
		if (discoveryCap > 0.0) counted = minf(counted, discoveryCap);
		return maxf(0.0, base) * (1.0 + maxf(0.0, lootBonus)) * (1.0 + counted);
	}

	// 屬性相剋與「對某種怪」的倍率 = 相剋 × (1 + 對種族 + 對階級 + 對屬性)。
	function elementDamageMultiplier(chart, raceBonus, rankBonus, elementBonus) {
		return chart * (1.0 + raceBonus + rankBonus + elementBonus);
	}

	// ATK（或 MATK）的百分比加成乘在素質算式的結果上。
	function attackWithPct(formulaValue, pct) {
		return formulaValue * (1.0 + pct);
	}

	// 實際爆擊率 = min(1, 未封頂爆擊率)（不低於 0）。
	function effectiveCritRate(rawCrit) {
		return Math.min(1.0, Math.max(0.0, rawCrit));
	}

	// 溢位爆傷：爆擊倍率 + max(0, 未封頂爆擊率 − 1) × 比例。
	function critDamageWithOverflow(critDamage, rawCrit, ratio) {
		return critDamage + Math.max(0.0, rawCrit - 1.0) * ratio;
	}

	function capLimit(caps, id) {
		const v = caps[id];
		return typeof v === "number" ? v : 0.0;
	}
	function capClamp(caps, id, x) {
		const cap = capLimit(caps, id);
		return cap > 0.0 ? minf(x, cap) : x;
	}

	function characterSheet(balance, options) {
		const formulas = balance.attribute_formulas || {};
		const curves = balance.curves || {};
		const caps = balance.caps || {};
		const classData = options.classData || {};
		const attrCurve = curves.attribute || {};
		const effective = ATTRIBUTE_IDS.map((id) =>
			effectiveAttribute(attrCurve, Number((options.allocated || {})[id] || 0), Number((options.bonus || {})[id] || 0))
		);
		const errors = [];
		const run = (id, extra) => {
			try {
				return evaluateFormula(String(formulas[id] || ""), ATTRIBUTE_NAMES.concat(CHARACTER_INPUTS[id]), effective.concat(extra));
			} catch (e) {
				errors.push(`${id}：${e.message}`);
				return 0.0;
			}
		};
		const weapons = balance.weapon_classes || {};
		const weapon = weapons[options.weaponClass] || {};
		const attackType = weapon.attack_type || classData.attack_type || "melee";
		const atkId = attackType === "melee" ? "atk_melee" : "atk_ranged";
		const haste = run("haste", [options.hasteBonus || 0]);
		const cooldown = curves.cooldown || {};
		const hpPerRun = Number(((balance.run_level || {}).hp_per_level) || 0);
		const sheet = {
			effective: effective,
			attackType: attackType,
			atkFormula: atkId,
			atk: attackWithPct(run(atkId, [options.equipmentAtk || 0]), options.atkPct || 0),
			matk: attackWithPct(run("matk", [options.equipmentMatk || 0]), options.matkPct || 0),
			haste: haste,
			cooldownRemaining: applyCurve(cooldown, haste + (options.cooldownPoints || 0)),
			critRaw: run("crit_rate", [options.critBonus || 0]),
			critRate: capClamp(caps, "crit_rate", run("crit_rate", [options.critBonus || 0])),
			critDamage: Number(((balance.combat_stats || {}).crit_damage_base) || 1.0),
			critOverflowRatio: Number(((balance.combat_stats || {}).crit_overflow_ratio) || 0.0),
			doubleCast: capClamp(caps, "double_cast_rate", run("double_cast_rate", [options.doubleCastBonus || 0])),
			evasionRaw: run("evasion_rate", [options.evasionBonus || 0]),
			maxHp:
				run("max_hp", [
					Number(classData.base_hp || 0),
					Number(classData.hp_per_base_level || 0),
					options.baseLevel || 1,
					options.hpFlat || 0,
					options.hpPct || 0,
				]) *
				(1.0 + hpPerRun * ((options.runLevel || 1) - 1)),
			regen: run("regen", [0]),
			healMultiplier: run("heal_multiplier", []),
			weaponInterval: Number(weapon.attack_interval || 1.0),
			castSingle: run("cast_time_single", [options.baseCast || 1.0, options.castSpeed || 0]),
			castArea: run("cast_time_area", [options.baseCast || 1.0, options.castSpeed || 0]),
			errors: errors,
		};
		sheet.evasion = capClamp(caps, "evasion", sheet.evasionRaw);
		sheet.attackInterval = run("attack_interval", [sheet.weaponInterval, haste]);
		return sheet;
	}

	const api = {
		MAX_INPUT,
		ATTRIBUTE_NAMES,
		ATTRIBUTE_IDS,
		CURVE_TYPES,
		CURVE_PARAMS,
		applyCurve,
		curveFormula,
		fmt,
		damageTaken,
		averageDamageTaken,
		cooldownMultiplier,
		cooldownReductionRatio,
		actualCooldown,
		pooledCooldown,
		qualityWeights,
		withoutBelow,
		toPercent,
		upgradeFactor,
		integerUpgrade,
		effectiveAttribute,
		evaluateFormula,
		characterSheet,
		capClamp,
		cardDropChance,
		elementDamageMultiplier,
		attackWithPct,
		effectiveCritRate,
		critDamageWithOverflow,
		roundAway,
	};
	if (typeof module !== "undefined" && module.exports) module.exports = api;
	else root.WbFormulas = api;
})(this);
