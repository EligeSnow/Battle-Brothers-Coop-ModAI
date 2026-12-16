// UI-only smoke test. No game, files outside the source or network.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const source = fs.readFileSync(path.join(__dirname, "coop_normal_menu.js"), "utf8");
let styles = 0, styleText = "", overlayClass = "";
let popupFactory;
const lines = [];
function jQuery(arg)
{
    if (arg === "#bbcoop-normal-style") return {length: styles};
    if (arg === "body") return {createPopupDialog: popupFactory};
    const node = {
        val: "",
        text(text) { this.val = text; return this; },
        append(child) { if (child.val) lines.push(child.val); return this; },
        appendTo(parent) { assert.equal(parent, "head"); styleText = this.val; ++styles; return this; }
    };
    return node;
}
const context = {$: jQuery};
vm.createContext(context);
vm.runInContext(source, context);
let className = "";
const button = { addClass(value) { className = value; } };
context.bbcoopStyleNormalMenuButton(button);
context.bbcoopStyleNormalMenuButton(button);
assert.equal(className, ""); // no outer focus border on the vanilla button
assert.ok(!styleText.includes(".bbcoop-normal-button"));
assert.ok(styleText.includes("background:#251910"));
assert.ok(styleText.includes("font-size:1.65rem"));
assert.equal(styles, 1);

let shown = 0, closed = 0, ok;
const moduleStub = {};
popupFactory = function (title, subtitle) {
    {
        ++shown;
        assert.equal(title, "Co-op");
        assert.equal(subtitle, "Private LAN playtest");
        return {
            addClass(value) {overlayClass=value;}, addPopupDialogContent() {},
            addPopupDialogOkButton(callback) { ok = callback; },
            destroyPopupDialog() { ++closed; }
        };
    }
};
context.bbcoopNormalMenuShow(moduleStub);
context.bbcoopNormalMenuShow(moduleStub);
assert.equal(shown, 1);
assert.equal(overlayClass, "bbcoop-normal-scrim");
assert.ok(lines.some(line => line.includes("co-op panel")));
assert.ok(lines.some(line => line.includes("does not start a network session")));
ok(moduleStub.mBBCoopSetupDialog);
assert.equal(closed, 1);
assert.equal(moduleStub.mBBCoopSetupDialog, null);
context.bbcoopNormalMenuShow(moduleStub);
assert.equal(shown, 2);
console.log("BB_NORMAL_MENU_UI=PASS style, one dialog, close and reopen");
