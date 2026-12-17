'use strict';
const assert = require('node:assert/strict');
const goods = require('./coop_market_partner_goods.js');
class Element {
    constructor(doc, tag) {
        this.ownerDocument = doc;
        this.tagName = tag;
        this.children = [];
        this.style = {};
        this.attrs = {};
        this.listeners = {};
        Object.defineProperty(this, 'innerHTML', {set() { throw Error('untrusted HTML'); }});
    }
    get firstChild() { return this.children[0]; }
    appendChild(n) { this.children.push(n); n.parentNode = this; }
    removeChild(n) { this.children.splice(this.children.indexOf(n), 1); n.parentNode = null; }
    setAttribute(k,v) { this.attrs[k] = v; }
    addEventListener(k,f) { this.listeners[k] = f; }
    click() { this.listeners.click({preventDefault(){}, stopPropagation(){}}); }
}
const doc={createElement(tag){return new Element(this,tag);}};
const anchor=doc.createElement('div'), calls=[];
const panel=goods.mount(anchor,(...args)=>calls.push(args),'en');
const tray=anchor.children[0], toggle=tray.children[0], drawer=tray.children[1], contents=drawer.children[1];
const row={ID:'party_A:7',Name:'<img src=x onerror=run()>',Price:901};
const view={Town:'3,-4',Revision:9,Rows:[row],Pending:false};
assert.equal(tray.style.display,'none');
assert.equal(panel.snapshot(view),false);
assert.equal(panel.enter('3,-4'),true);
assert.equal(panel.snapshot({...view,Town:'4,-4'}),false);
assert.equal(panel.snapshot(view),true);
assert.equal(toggle.textContent,"Partner's goods");
assert.equal(drawer.style.display,'none');
toggle.click();
assert.equal(contents.children[0].children[0].textContent,row.Name);
assert.equal(contents.children[0].children[1].textContent,'901');
const first=contents.children[0].children[2];
first.click(); first.click();
assert.deepEqual(calls,[[9,'party_A:7']]);
assert.equal(contents.children[0].children[2].disabled,true);
assert.equal(panel.snapshot({...view,Revision:8}),false);
assert.equal(panel.snapshot(view),true);
contents.children[0].children[2].click();
assert.equal(calls.length,1);
assert.equal(panel.rejectedBeforeRequest(9,'party_A:8'),false);
assert.equal(panel.snapshot({...view,Pending:true}),true);
assert.equal(panel.rejectedBeforeRequest(9,'party_A:7'),false);
assert.equal(panel.snapshot({...view,Pending:false,Rows:[]}),true);
assert.equal(contents.children.length,0);
assert.equal(panel.snapshot({...view,Revision:10,Rows:[{...row,Price:902}]}),true);
const current=contents.children[0].children[2];
current.click(); current.click();
assert.deepEqual(calls,[[9,'party_A:7'],[10,'party_A:7']]);
panel.clear();
current.click();
assert.equal(calls.length,2);
assert.equal(tray.style.display,'none');
assert.equal(panel.snapshot(view),false);
assert.equal(panel.enter('-0,4'),false);
panel.dispose();
assert.equal(anchor.children.length,0);
console.log('BB_COOP_MARKET_PARTNER_GOODS_UI_PASS');
