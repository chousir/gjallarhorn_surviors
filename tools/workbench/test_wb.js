// 調參工作台的 node 測試（check.ps1 會跑）：node tools/workbench/test_wb.js
// 1. JS 公式鏡像（wb_formulas.js）和 Godot 算的黃金向量（wb_golden.js）一致。
// 2. 錨點（tests/fixtures/balance_anchors.json，已包進 wb_golden.js）用明確參數在 JS 也成立。
// 3. 匯出的原文修補（wb_json.js）：改一個值，輸出和原檔的差異只有那個值。
// 不檢查 data/ 的現值（那是 GUT 的事），所以改資料不會讓這裡變紅；data/ 的檔只拿來當修補的樣本。
"use strict";

const fs = require("fs");
const path = require("path");
const F = require("./wb_formulas.js");
const J = require("./wb_json.js");
const G = require("./wb_golden.js");

const ROOT = path.resolve(__dirname, "..", "..");
let failures = 0;
let checks = 0;

function fail(message) {
	failures++;
	if (failures <= 40) console.log("  [失敗] " + message);
}

function num(x) {
	if (x === "nan") return NaN;
	if (x === "inf") return Infinity;
	if (x === "-inf") return -Infinity;
	return x;
}

function close(actual, expected, rel, label) {
	checks++;
	const e = num(expected);
	if (Number.isNaN(e) ? Number.isNaN(actual) : actual === e) return;
	const diff = Math.abs(actual - e);
	if (Number.isFinite(diff) && diff <= Math.max(1e-12, rel * Math.abs(e))) return;
	fail(`${label}：JS ${actual}，Godot ${e}`);
}

function equal(actual, expected, label) {
	checks++;
	if (actual !== expected) fail(`${label}：得到 ${JSON.stringify(actual)}，應為 ${JSON.stringify(expected)}`);
}

function section(name, fn) {
	const before = failures;
	const beforeChecks = checks;
	try {
		fn();
	} catch (e) {
		fail(`${name} 丟出錯誤：${e.stack || e}`);
	}
	console.log(`${failures === before ? "[通過]" : "[失敗]"} ${name}（${checks - beforeChecks} 項）`);
}

// ==== 1. 黃金向量 ====

section("曲線的種類和 Godot 一致", () => {
	const types = [...new Set(G.curves.map((c) => c.definition.type))].sort();
	equal(JSON.stringify(types), JSON.stringify([...F.CURVE_TYPES].sort()), "曲線種類");
});

section("曲線 Curves.apply", () => {
	for (const c of G.curves) {
		c.inputs.forEach((x, k) => close(F.applyCurve(c.definition, num(x)), c.outputs[k], 1e-12, `${JSON.stringify(c.definition)} x=${x}`));
	}
});

section("承傷 damage_taken、average_damage_taken", () => {
	for (const c of G.damage_taken) {
		if (c.args) close(F.damageTaken(...c.args), c.hit, 1e-12, `damage_taken ${JSON.stringify(c.args)}`);
		else close(F.averageDamageTaken(...c.average_args), c.average, 1e-12, `average ${JSON.stringify(c.average_args)}`);
	}
});

section("品質權重（兩種發現率模型、排除低品質）", () => {
	for (const c of G.quality) {
		const weights = F.qualityWeights(c.config, num(c.discovery));
		c.weights.forEach((w, k) => close(weights[k], w, 1e-6, `${c.config.discovery_model} d=${c.discovery} [${k}]`));
		[1, 2].forEach((min, m) => {
			const excluded = F.withoutBelow(weights, min);
			c.without_below_1_2[m].forEach((w, k) => close(excluded[k], w, 1e-6, `without_below ${min} [${k}]`));
		});
	}
});

section("強化倍率與整數詞條（傳說三種模式）", () => {
	for (const c of G.upgrades) {
		close(F.upgradeFactor(c.config, c.quality), c.factor, 1e-9, `${c.config.legendary_upgrade_mode} q=${c.quality} 倍率`);
		equal(F.integerUpgrade(c.config, c.quality), c.integer, `${c.config.legendary_upgrade_mode} q=${c.quality} 整數`);
	}
});

section("冷卻（併入急速、舊的分開曲線）", () => {
	const curve = { type: "inverse", base: 100.0 };
	for (const c of G.cooldown) {
		const [base, haste, points] = c.args;
		close(F.pooledCooldown(base, haste, points, curve), c.pooled, 1e-12, `pooled ${c.args}`);
		close(F.actualCooldown(base, haste, 100.0, points, 0.25, 20.0), c.separate, 1e-12, `separate ${c.args}`);
	}
});

section("素質的有效點數", () => {
	for (const c of G.effective_attributes) {
		close(F.effectiveAttribute(c.curve, c.allocated, c.bonus), c.value, 1e-12, `${JSON.stringify(c.curve)} ${c.allocated}+${c.bonus}`);
	}
});

section("卡片機率（發現率加成與上限）", () => {
	if (!G.element_damage || G.element_damage.length === 0) fail("wb_golden.js 沒有 element_damage");
	for (const c of G.element_damage || []) close(F.elementDamageMultiplier(...c.args), c.value, 1e-12, `element_damage ${JSON.stringify(c.args)}`);
	if (!G.attack_pct || G.attack_pct.length === 0) fail("wb_golden.js 沒有 attack_pct");
	for (const c of G.attack_pct || []) close(F.attackWithPct(...c.args), c.value, 1e-12, `attack_pct ${JSON.stringify(c.args)}`);
	if (!G.crit_overflow || G.crit_overflow.length === 0) fail("wb_golden.js 沒有 crit_overflow");
	for (const c of G.crit_overflow || []) {
		close(F.effectiveCritRate(c.args[1]), c.rate, 1e-12, `crit_rate ${JSON.stringify(c.args)}`);
		close(F.critDamageWithOverflow(...c.args), c.value, 1e-12, `crit_overflow ${JSON.stringify(c.args)}`);
	}
	if (!G.card_drop || G.card_drop.length === 0) fail("wb_golden.js 沒有 card_drop");
	for (const c of G.card_drop || []) close(F.cardDropChance(...c.args), c.value, 1e-12, `card_drop ${JSON.stringify(c.args)}`);
});

section("算式（Godot Expression 子集）", () => {
	for (const c of G.formulas) {
		close(F.evaluateFormula(c.text, c.names, c.inputs), c.value, 1e-12, `${c.text} ${JSON.stringify(c.inputs)}`);
	}
	for (const bad of ["1 +", "x if x else 1", "foo(1)", "3.5 % 2", "y + 1"]) {
		checks++;
		let threw = false;
		try {
			F.evaluateFormula(bad, ["x"], [1]);
		} catch (e) {
			threw = true;
		}
		if (!threw) fail(`壞算式應該丟錯誤：${bad}`);
	}
});

// ==== 2. 錨點（明確參數）====

section("錨點（respones 第十節）", () => {
	const A = G.anchors;
	const tol = A.relative_tolerance;
	for (const a of A.curve_anchors) close(F.applyCurve(a.params, a.input), a.expected, tol, `錨點 ${a.id}`);
	const cd = A.curve_anchors.find((a) => a.curve === "cooldown");
	close(F.applyCurve(cd.params, A.agi_cooldown.haste), A.agi_cooldown.remaining, tol, "99 AGI 的冷卻");
	const d = A.damage_taken;
	const defPct = F.applyCurve({ type: "ratio", constant: 80.0 }, d.def);
	const hit = F.damageTaken(d.hit, d.armor, d.reduction, defPct, 0.6, 1.0, d.rounding);
	close(hit, d.expected_hit, 0, "承傷單擊");
	checks++;
	if (Math.abs(F.averageDamageTaken(hit, d.evasion) - d.expected_average) > d.absolute_tolerance) fail("承傷平均");
	const percent = F.toPercent(F.qualityWeights(A.discovery.params, A.discovery.discovery));
	percent.forEach((p, k) => {
		checks++;
		if (Math.abs(p - A.discovery.expected_percent[k]) > 0.01) fail(`發現率 +100% 第 ${k} 階：${p}`);
	});
});

// ==== 3. 匯出的原文修補 ====

function dataFiles(dir) {
	const out = [];
	for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
		const full = path.join(dir, entry.name);
		if (entry.isDirectory()) out.push(...dataFiles(full));
		else if (entry.name.endsWith(".json")) out.push(full);
	}
	return out.sort();
}

function sameExcept(original, changed, leafPath) {
	const key = J.pathKey(leafPath);
	for (const p of J.leaves(original)) {
		if (J.pathKey(p) === key) continue;
		if (JSON.stringify(J.getPath(original, p)) !== JSON.stringify(J.getPath(changed, p))) return J.pathKey(p);
	}
	return "";
}

function changedValue(old) {
	if (typeof old === "number") return Number.isInteger(old) ? old + 7 : old * 1.5 + 0.25;
	if (typeof old === "boolean") return !old;
	if (typeof old === "string") return old + "_x";
	return undefined;
}

function checkLeaf(text, obj, leafPath, label) {
	const old = J.getPath(obj, leafPath);
	const next = changedValue(old);
	if (next === undefined) return;
	const out = J.patch(text, [{ path: leafPath, value: next }]);
	const span = J.spans(text).get(J.pathKey(leafPath));
	const newSpan = J.spans(out).get(J.pathKey(leafPath));
	checks++;
	if (out.slice(0, span.start) !== text.slice(0, span.start) || out.slice(newSpan.end) !== text.slice(span.end)) {
		fail(`${label} ${leafPath.join(".")}：值以外的字元變了`);
		return;
	}
	const parsed = JSON.parse(out);
	checks++;
	const got = J.getPath(parsed, leafPath);
	if (typeof next === "number" ? Math.abs(got - next) > 1e-9 * Math.abs(next) : got !== next) fail(`${label} ${leafPath.join(".")}：重讀得到 ${got}`);
	const other = sameExcept(obj, parsed, leafPath);
	checks++;
	if (other) fail(`${label} ${leafPath.join(".")}：連帶改到 ${other}`);
}

section("數字的寫法", () => {
	equal(J.formatNumber(100, "100.0"), "100.0", "小數的整數值補 .0");
	equal(J.formatNumber(8, "8"), "8", "整數維持整數");
	equal(J.formatNumber(2.5, "2"), "2.5", "整數改成小數");
	equal(J.formatNumber(0.1 + 0.2, "0.3"), "0.3", "去掉浮點雜訊");
	equal(J.formatNumber(-0.05, "0.1"), "-0.05", "負數");
	equal(J.patch('{\n\t"a": [1, 2.0, "x"],\n\t"b": true\n}\n', [{ path: ["a", 1], value: 3 }]), '{\n\t"a": [1, 3.0, "x"],\n\t"b": true\n}\n', "單行陣列的元素");
	equal(J.patch('{"a": 0.50, "b": "\\u00e9", "c": 1}', [{ path: ["a"], value: 0.5 }, { path: ["b"], value: "é" }, { path: ["c"], value: 2 }]), '{"a": 0.50, "b": "\\u00e9", "c": 2}', "值沒變就保留舊寫法");
	equal(J.patch('{"a": 0.50}', [{ path: ["a"], value: 0.75 }]), '{"a": 0.75}', "值變了才改寫");
	equal(J.patch('{"a": "linear", "b": false}', [{ path: ["a"], value: "soft_cap" }, { path: ["b"], value: true }]), '{"a": "soft_cap", "b": true}', "字串與真假值");
	checks++;
	let threw = false;
	try {
		J.patch('{"a": {"b": 1}}', [{ path: ["a"], value: 2 }]);
	} catch (e) {
		threw = true;
	}
	if (!threw) fail("改物件應該丟錯誤");
});

section("所有 data/ 檔：每個值改成自己，輸出逐字相同；沒有 BOM、沒有 CRLF", () => {
	for (const file of dataFiles(path.join(ROOT, "data"))) {
		const text = fs.readFileSync(file, "utf8");
		const obj = JSON.parse(text);
		const changes = J.leaves(obj).filter((p) => p.length > 0).map((p) => ({ path: p, value: J.getPath(obj, p) }));
		const out = J.patch(text, changes.filter((c) => c.value !== null));
		const rel = path.relative(ROOT, file);
		equal(out === text, true, `${rel} 原值寫回`);
		equal(out.charCodeAt(0) === 0xfeff, false, `${rel} 沒有 BOM`);
		equal(out.includes("\r\n"), text.includes("\r\n"), `${rel} 換行不變`);
	}
});

section("數值核心的檔：每個值單獨改一次，只有那個值不同", () => {
	for (const rel of ["data/stats/curves.json", "data/stats/quality.json", "data/stats/attributes.json", "data/draft/level_up.json", "data/economy/potions.json"]) {
		const text = fs.readFileSync(path.join(ROOT, rel), "utf8");
		const obj = JSON.parse(text);
		for (const leafPath of J.leaves(obj)) if (leafPath.length) checkLeaf(text, obj, leafPath, rel);
	}
});

section("其他 data/ 檔：每 23 個值抽一個改", () => {
	let n = 0;
	for (const file of dataFiles(path.join(ROOT, "data"))) {
		const text = fs.readFileSync(file, "utf8");
		const obj = JSON.parse(text);
		for (const leafPath of J.leaves(obj)) {
			if (leafPath.length && n++ % 23 === 0) checkLeaf(text, obj, leafPath, path.relative(ROOT, file));
		}
	}
});

// ==== 4. 角色數值（手算的小例子，不讀 data/）====

section("角色數值模擬（手算例）", () => {
	const balance = {
		attribute_formulas: {
			atk_melee: "equipment_atk + 3 * strength",
			atk_ranged: "equipment_atk + strength + 3 * dexterity",
			matk: "equipment_matk + 3 * intelligence",
			haste: "agility + bonus",
			crit_rate: "0.01 * luck + bonus",
			double_cast_rate: "0.01 * dexterity + bonus",
			evasion_rate: "0.01 * agility + bonus",
			max_hp: "(class_base + class_growth * base_level + flat_bonus) * (1 + 0.02 * vitality + hp_pct_bonus)",
			regen: "0.1 * vitality + bonus",
			heal_multiplier: "1 + 0.02 * vitality",
			attack_interval: "weapon_interval * 100 / (100 + haste)",
			cast_time_single: "base_cast",
			cast_time_area: "base_cast",
		},
		curves: { attribute: { type: "soft_cap", threshold: 50, cap: 150, source: "allocated" }, cooldown: { type: "inverse", base: 100 } },
		caps: { evasion: 0.5, crit_rate: 1.0 },
		weapon_classes: { staff: { attack_interval: 1.2, attack_type: "ranged" } },
		run_level: { hp_per_level: 0.005 },
	};
	const sheet = F.characterSheet(balance, {
		classData: { attack_type: "melee", base_hp: 100, hp_per_base_level: 5 },
		weaponClass: "staff",
		allocated: { str: 10, agi: 80, vit: 0, int: 0, dex: 20, luk: 0 },
		bonus: { agi: 10 },
		baseLevel: 2,
		runLevel: 3,
		equipmentAtk: 5,
	});
	equal(sheet.errors.length, 0, "沒有算式錯誤");
	equal(sheet.atkFormula, "atk_ranged", "武器類別決定 ATK 算式");
	close(sheet.atk, 5 + 10 + 60, 1e-12, "ATK");
	const agi = 50 + (100 * 30) / (100 + 30) + 10;
	close(sheet.haste, agi, 1e-12, "急速（配點遞減、加成不遞減）");
	close(sheet.cooldownRemaining, 1 / (1 + agi / 100), 1e-12, "冷卻剩餘");
	close(sheet.evasion, 0.5, 1e-12, "迴避夾在上限");
	close(sheet.maxHp, 110 * 1.01, 1e-12, "最大 HP × 本局等級");
	close(sheet.attackInterval, (1.2 * 100) / (100 + agi), 1e-12, "普攻間隔");
});

console.log("");
if (failures > 0) {
	console.log(`[test_wb] ${failures} 項失敗（共 ${checks} 項）`);
	process.exit(1);
}
console.log(`[test_wb] 全數通過（${checks} 項）`);
