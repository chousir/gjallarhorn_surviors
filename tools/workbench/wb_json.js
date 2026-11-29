// 調參工作台的 JSON 原文修補：匯出時只替換改過的值，其他字元（tab 縮排、_doc、鍵的順序、單行陣列、
// 換行）一個都不動。做法是掃一遍原文，記下每個值在原文中的位置（路徑 → [開始, 結束)），再從後往前替換。
// 不新增鍵、不刪鍵（schema 閘門不准有沒記載的欄位，工作台只改已經存在的值）。
// 一般的 <script> 載入時是全域 WbJson；node 用 require。
(function (root) {
	"use strict";

	function pathKey(path) {
		return JSON.stringify(path);
	}

	// 掃描原文：回傳 Map(路徑鍵 → {start, end, path})。語法錯誤丟出錯誤（附位置）。
	function spans(text) {
		const result = new Map();
		let k = 0;
		const fail = (message) => {
			const line = text.slice(0, k).split("\n").length;
			throw new Error(`JSON 第 ${line} 行：${message}`);
		};
		const ws = () => {
			while (k < text.length && " \t\r\n﻿".includes(text[k])) k++;
		};
		function str() {
			if (text[k] !== '"') fail("這裡要字串");
			const start = k;
			k++;
			while (k < text.length && text[k] !== '"') {
				if (text[k] === "\\") k++;
				k++;
			}
			if (k >= text.length) fail("字串沒有結束");
			k++;
			return JSON.parse(text.slice(start, k));
		}
		function value(path) {
			ws();
			const start = k;
			const c = text[k];
			if (c === "{") {
				k++;
				ws();
				if (text[k] === "}") k++;
				else {
					for (;;) {
						ws();
						const key = str();
						ws();
						if (text[k] !== ":") fail("這裡要冒號");
						k++;
						value(path.concat([key]));
						ws();
						if (text[k] === ",") {
							k++;
							continue;
						}
						if (text[k] === "}") {
							k++;
							break;
						}
						fail("這裡要逗號或 }");
					}
				}
			} else if (c === "[") {
				k++;
				ws();
				if (text[k] === "]") k++;
				else {
					for (let index = 0; ; index++) {
						value(path.concat([index]));
						ws();
						if (text[k] === ",") {
							k++;
							continue;
						}
						if (text[k] === "]") {
							k++;
							break;
						}
						fail("這裡要逗號或 ]");
					}
				}
			} else if (c === '"') {
				str();
			} else {
				const m = /^(-?\d+(\.\d+)?([eE][+-]?\d+)?|true|false|null)/.exec(text.slice(k, k + 40));
				if (!m) fail("看不懂的值");
				k += m[0].length;
			}
			result.set(pathKey(path), { start: start, end: k, path: path });
		}
		value([]);
		ws();
		if (k !== text.length) fail("結尾有多餘的字");
		return result;
	}

	// 數字的寫法：原本寫成小數（有小數點或指數）的維持小數（整數值補 .0）；原本是整數、新值也是整數就寫整數。
	// toPrecision(12) 去掉浮點雜訊（0.1 + 0.2 寫成 0.3）。
	function formatNumber(value, oldLiteral) {
		if (!Number.isFinite(value)) throw new Error("數值不是有限數字");
		const clean = Object.is(value, -0) ? -0 : Number(value.toPrecision(12));
		const wasFloat = /[.eE]/.test(oldLiteral || "");
		let text = Object.is(clean, -0) ? "-0" : String(clean);
		if (/e/.test(text)) return text;
		if (Number.isInteger(clean) && wasFloat) text += ".0";
		return text;
	}

	// 值沒變就原樣保留舊寫法（手打的 0.50、\u 跳脫都不會被改寫）。
	function literal(value, oldLiteral) {
		try {
			const old = JSON.parse(oldLiteral);
			if (old === value && Object.is(old, -0) === Object.is(value, -0)) return oldLiteral;
		} catch (e) {
			// 舊值看不懂就照新值寫。
		}
		if (typeof value === "number") return formatNumber(value, oldLiteral);
		if (typeof value === "boolean") return value ? "true" : "false";
		if (typeof value === "string") return JSON.stringify(value);
		throw new Error("只能改數字、字串、真假值");
	}

	// changes：[{path, value}]。回傳修補後的原文；路徑不存在或指到物件／陣列時丟錯誤。
	function patch(text, changes) {
		const map = spans(text);
		const edits = changes.map((change) => {
			const span = map.get(pathKey(change.path));
			if (!span) throw new Error(`找不到 ${change.path.join(".")}`);
			const old = text.slice(span.start, span.end);
			if (old[0] === "{" || old[0] === "[") throw new Error(`${change.path.join(".")} 不是單一值`);
			return { start: span.start, end: span.end, text: literal(change.value, old) };
		});
		edits.sort((a, b) => b.start - a.start);
		for (let i = 1; i < edits.length; i++) {
			if (edits[i].end > edits[i - 1].start) throw new Error("兩個修改重疊");
		}
		let out = text;
		for (const e of edits) out = out.slice(0, e.start) + e.text + out.slice(e.end);
		return out;
	}

	// 取物件裡某路徑的值（不存在回傳 undefined）。
	function getPath(obj, path) {
		let node = obj;
		for (const key of path) {
			if (node === null || typeof node !== "object" || !(key in node)) return undefined;
			node = node[key];
		}
		return node;
	}

	// 所有葉節點（數字、字串、真假值、null）的路徑。
	function leaves(obj, prefix, out) {
		const result = out || [];
		const path = prefix || [];
		if (obj !== null && typeof obj === "object") {
			for (const key of Object.keys(obj)) leaves(obj[key], path.concat([Array.isArray(obj) ? Number(key) : key]), result);
		} else {
			result.push(path);
		}
		return result;
	}

	const api = { spans, patch, formatNumber, getPath, leaves, pathKey };
	if (typeof module !== "undefined" && module.exports) module.exports = api;
	else root.WbJson = api;
})(this);
