dofile("src/scripts/coop_world_resource_observation_qa.nut");
local probe=coop_world_resource_observation_qa;
function must(v,s){if(!v)throw s;}
function sample(role,wages)
{
    return {Role=role,Assets={},Day=2,Hour=9,Paid=1,TickHour=8,FoodClock=10.0,
        Money=777,Food=30.0,Wages=wages,Paused=false,Consuming=true,Goose=false};
}
local a=sample("party_A",19), b=sample("party_B",38);
local ax=clone a, bx=clone b;
ax.Paid=2;ax.TickHour=9;ax.FoodClock=11.0;ax.Money=758;ax.Food=29.25;
bx.Paid=2;bx.TickHour=9;bx.FoodClock=11.0;bx.Money=739;bx.Food=28.5;
local x=probe.transition(a,ax), y=probe.transition(b,bx);
must(x.Hour && x.HourlyTick && x.Wage && x.DailyTick && x.MoneyDelta==-19 &&
    x.ExpectedMoneyDelta==-19 && x.FoodRawDelta==0.75 && x.FoodClockDelta==1.0,"host stock event");
must(y.MoneyDelta==-38 && y.ExpectedMoneyDelta==-38 && y.FoodRawDelta==1.5,"guest distinct local economy");
must(probe.transition(a,bx)==null,"never compare two companies");
local same=clone ax; must(probe.transition(ax,same)==null,"no due update, no duplicate");
local hour=clone ax; hour.Hour=10;
same.Hour=10;same.TickHour=10;same.FoodClock=12;
local z=probe.transition(hour,same);
must(z.Hour && !z.Wage && z.ExpectedMoneyDelta==0,"hourly is not daily");
a.Paused=true;must(probe.transition(a,ax)==null,"paused no result");a.Paused=false;
a.Consuming=false;must(probe.transition(a,ax)==null,"stock assets disabled");
print("BB_COOP_WORLD_RESOURCE_OBSERVATION_PASS\n");
