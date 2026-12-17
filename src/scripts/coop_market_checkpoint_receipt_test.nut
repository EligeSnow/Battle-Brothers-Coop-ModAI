dofile("src/scripts/coop_market_checkpoint_receipt.nut");
local module=coop_market_checkpoint_receipt;
function need(_v,_m){if(!_v)throw _m;}
function stash(_items){return {Items=_items,getItems=function(){return this.Items;}};}
local item="MR1,4,1000,3", alt="MR1,4,1000,4";
local codec={ build=@(s) s=="MR1,4,1000,3" || s=="MR1,4,1000,4" ? {Body=s}:null,
              encode=@(o) o.Body };
local a={Seed="20261206",Trade="982",X=69,Y=-75,Role="party_A",Buyer="party_B",Item=item,Gold=1249};
local b=clone a;b.Role="party_B";b.Gold=421;
local ra=module.text(a,codec),rb=module.text(b,codec);
need(ra!=null && rb!=null && ra!=rb,"separate canonical save receipts");
local stock=stash([null]), sa=stash([null]), sb=stash([codec.build(item)]);
need(module.verify(ra,a,stock,sa,1249,codec) && module.verify(rb,b,stock,sb,421,codec),
     "only exact buyer has one item and each role keeps its own funds");
need(!module.verify(ra,b,stock,sb,421,codec),"swapped role files");
need(!module.verify(rb,b,stock,sb,422,codec),"wrong balance");
need(!module.verify(rb,b,stock,stash([codec.build(alt)]),421,codec),"wrong ammunition state");
need(!module.verify(rb,b,stock,stash([codec.build(item),codec.build(item)]),421,codec),"duplicate ownership");
need(!module.verify(rb,b,stash([codec.build(item)]),sb,421,codec),"duplicate vendor listing");
need(module.parse(rb+";other=1",codec)==null && module.parse("MCS1;seed="+a.Seed,codec)==null,"reject malformed");
print("BB_COOP_MARKET_CHECKPOINT_RECEIPT_QA=PASS\n");
