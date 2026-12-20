// Conservative native movement journal. It does not choose, move, or spend
// anything; peers compare the ordered stock callbacks before releasing a turn.
this.coop_scoped_ai_route <- {
    Limit=8,
    function integer(v,lo,hi){
        return typeof v=="integer"&&v>=lo&&v<=hi;
    },
    function point(v){
        return typeof v=="table"&&"X" in v&&"Y" in v&&"Z" in v&&
            this.integer(v.X,0,127)&&this.integer(v.Y,0,127)&&this.integer(v.Z,-16,16);
    },
    function same(a,b){
        return this.point(a)&&this.point(b)&&a.X==b.X&&a.Y==b.Y&&a.Z==b.Z;
    },
    function pointOf(tile){
        if(tile==null)return null;
        local q=tile.SquareCoords,p={X=q.X,Y=q.Y,Z=tile.Level};
        return this.point(p)?p:null;
    },
    function start(origin,ap,fat){
        if(!this.point(origin)||!this.integer(ap,1,80)||!this.integer(fat,0,2000))return null;
        return {Origin=clone origin,StartingAP=ap,StartingFat=fat,Last=clone origin,
            AP=ap,Fat=fat,Path=[],Used={},Bad=false,Closed=false};
    },
    function append(r,to,level,ap,fat,adjacent){
        if(r==null||r.Closed||r.Bad)return false;
        local key=this.point(to)?to.X+":"+to.Y:null;
        if(key==null||adjacent!=true||r.Path.len()>=this.Limit||
           (to.X==r.Origin.X&&to.Y==r.Origin.Y)||key in r.Used||
           !this.integer(level,-3,3)||to.Z-r.Last.Z!=level||
           !this.integer(ap,0,r.AP-1)||!this.integer(fat,r.Fat+1,2000)){
            r.Bad=true;return false;
        }
        local at=clone to;
        r.Path.push({To=at,Level=level,AP=ap,Fat=fat});
        r.Last=at;r.AP=ap;r.Fat=fat;r.Used[key]<-true;
        return true;
    },
    function finish(r,actual,ap,fat){
        if(r==null||r.Bad||r.Closed||r.Path.len()==0||!this.same(r.Last,actual)||
           ap!=r.AP||fat!=r.Fat)return null;
        r.Closed=true;
        local out="";
        foreach(s in r.Path){
            if(out!="")out+="/";
            out+=this.stepKey(s);
        }
        return out;
    },
    function stepKey(s){
        return s.To.X+","+s.To.Y+","+s.To.Z+","+s.Level+","+s.AP+","+s.Fat;
    },
    function split(s,delimiter,limit){
        if(typeof s!="string"||s.len()==0||s.len()>256)return null;
        local parts=[],at=0;
        while(true){
            local i=s.find(delimiter,at),end=i==null?s.len():i;
            if(end==at||parts.len()==limit)return null;
            parts.push(s.slice(at,end));
            if(i==null)return parts;
            at=i+1;
        }
    },
    function number(s){
        if(typeof s!="string"||s.len()<1||s.len()>4)return null;
        local digit=false;
        foreach(i,c in s){
            if(i==0&&c==45)continue;
            if(c<48||c>57)return null;
            digit=true;
        }
        if(!digit)return null;
        local n=s.tointeger();
        return n.tostring()==s?n:null;
    },
    function decode(text,origin,ap,fat,adjacent){
        if(typeof adjacent!="function")return null;
        local r=this.start(origin,ap,fat),steps=this.split(text,"/",this.Limit);
        if(r==null||steps==null)return null;
        foreach(raw in steps){
            local args=this.split(raw,",",6),v=[];
            if(args==null||args.len()!=6)return null;
            foreach(s in args){local n=this.number(s);if(n==null)return null;v.push(n);}
            local to={X=v[0],Y=v[1],Z=v[2]};
            if(!this.point(to)||!this.append(r,to,v[3],v[4],v[5],adjacent(r.Last,to)))return null;
        }
        if(this.finish(r,r.Last,r.AP,r.Fat)!=text)return null;
        return r;
    },
    function equivalent(expected,seen){
        if(expected==null||seen==null||!expected.Closed||!seen.Closed||
            expected.Path.len()!=seen.Path.len()||!this.same(expected.Origin,seen.Origin)||
            expected.StartingAP!=seen.StartingAP||expected.StartingFat!=seen.StartingFat)return false;
        foreach(i,s in expected.Path)if(this.stepKey(s)!=this.stepKey(seen.Path[i]))return false;
        return true;
    }
};
