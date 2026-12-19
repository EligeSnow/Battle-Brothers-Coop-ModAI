# Battle Brothers 1.5.0.15: weapon abilities, perks and equipment actions
# Оружейные умения, перки и действия с экипировкой

Status / Статус: **stock source audit and test plan, not multiplayer coverage** /
**аудит штатных исходников и план тестов, не подтверждение работы в коопе**.

## Scope and evidence / Границы и источники

Use the pinned GOG 1.5.0.15 extracts. Starting points are item registrations
in scripts/items/weapons and scripts/items/shields, including their stock
subdirectories (named, legendary and DLC items). Resolve each referenced
scripts/skills/actives file to its exact engine ID (m.ID); labels and filenames
can differ. This accounts for **63 distinct direct weapon/shield active IDs**.
Representative source item names are given below; they do not imply that
every item is obtainable by the player. Items and perks are separate scoped
sources, not more entries in the 63. No original script is copied.

Источник: закреплённые версии GOG 1.5.0.15. От регистрации умения в штатном
файле предмета сверяем точный ID в файле самого умения; перевод или имя
файла могут отличаться. Включены именные, легендарные и DLC-предметы; наличие
регистрации не означает, что предмет доступен игроку. За рамками этого
списка: умения модов, врождённые способности противников и сюжетные
действия, которые не приходят от оружия, вещей или перков.

## Weapon and shield: 63 / Оружие и щиты: 63

| Effect / Эффект | Exact active IDs / Точные ID | Representative item registration / Примеры регистрации | Paired-client witness / Проверка на двух клиентах |
|---|---|---|---|
| Single-target direct, reach and damage rules / Один противник, дальность и правила урона | actives.bash, actives.batter, actives.chop, actives.crumble, actives.crush_armor, actives.deathblow, actives.demolish_armor, actives.flail, actives.hammer, actives.impale, actives.lash, actives.overhead_strike, actives.prong, actives.puncture, actives.slash, actives.stab, actives.strike, actives.thrust | polehammer (batter/demolish_armor), warhammer (hammer/crush_armor), Qatal dagger (deathblow), dagger (puncture), spetum (prong), billhook (strike), flail (flail/lash) | Hit and miss: same paid AP/fatigue, head/body armor, HP and logs. Verify two-tile reach, an armored Puncture target and Deathblow with/without target debuff. / Попадание и промах: одинаковые ОД, усталость, здоровье и броня головы/тела; две клетки, пробитие брони и Deathblow со статусом и без. |
| Status, finishing, multiple hits on one actor / Статусы, добивание, несколько ударов по одной цели | actives.cascade, actives.cleave, actives.cudgel, actives.decapitate, actives.gash, actives.hail, actives.knock_out, actives.knock_over, actives.pound, actives.rupture, actives.smite, actives.split_man, actives.strike_down, actives.whip | Three-headed flail (cascade/hail), two-handed mace (cudgel/strike_down), polemace (knock_over), goblin pike (rupture), greataxe (split_man), cleaver (cleave/decapitate), shamshir (gash), battle whip (whip), two-handed hammer (smite) | Assert ordered sub-hits, both head/body damage on Split Man, bleed stack/countdown, daze/stun/immunity, delayed death/decapitation and no duplicate turn advance. / Порядок попаданий, урон голове и телу, стаки кровотечения, оглушение и иммунитет, добивание без двойного перехода хода. |
| Line, arc, ring, cone or chain / Линия, дуга, кольцо, конус или цепь | actives.fire_handgonne, actives.ignite_firelance, actives.reap, actives.round_swing, actives.shatter, actives.slash_lightning, actives.split, actives.split_axe, actives.swing, actives.thresh | Handgonne, Fire Lance, swordlance/warscythe (reap), greatsword (split/swing), bardiche (split_axe), greataxe (round_swing), two-handed hammer (shatter), Lightbringer sword (slash_lightning), two-handed flail (thresh) | Compare exact tile orientation, ordered victims and ally collateral wherever stock permits it. Include empty/blocked cells, early kill, knockback mid-arc, and wait for asynchronous fire/chain callbacks before turn handoff. / Сверить клетки, порядок целей и штатный урон своим. Проверить пустые клетки, смерть в начале серии, отбрасывание и отложенные эффекты до перехода хода. |
| Pull, push, disarm and shield break / Притягивание, толчок, обезоруживание и разрушение щита | actives.disarm, actives.hook, actives.knock_back, actives.repel, actives.split_shield | Battle whip, billhook, shields, pikes, axe | Empty/blocked edge, rooted, immune or unarmed target; destination, height/fall damage, status and cancellation of stances, disarm expiry, shield condition/break and removal of shield-granted buttons. / Проверить свободную/занятую клетку, край, удерживаемую цель, перепад высоты, отмену стоек, срок обезоруживания, износ и исчезновение сломанного щита. |
| Self/ally stance, buff and reactions / Стойки, усиления и ответные действия | actives.drums_of_war, actives.riposte, actives.shieldwall, actives.spearwall | Drum item, sword, shield, spear. Follow the associated effects scripts, not just the initial onUse. / Проверять также скрипты эффектов, а не только нажатие. | Cost once; visible status, adjacent allied shield bonus, exact next-turn expiry; Riposte miss-versus-hit and Spearwall movement with hit, miss and rejected contact. Cover both ownership directions and proper removal on swap/disable as stock dictates. / ОД один раз, срок эффекта, соседний щит, ответ при промахе, остановка/проход при Spearwall, штатная отмена при смене предмета или статусе. |
| Movement plus attack / Перемещение с ударом | actives.lunge | Fencing sword | Verify destination/occupancy, obstruction, rooted or failed move, damage only after the actual movement and reactions, no extra ZOC or movement debit. / Клетка, блокировка, обездвиживание, сначала движение и реакции, потом удар без повторных затрат. |
| Single projectile, ammunition and reload / Выстрел, бросок, боеприпасы и перезарядка | actives.aimed_shot, actives.quick_shot, actives.reload_bolt, actives.reload_handgonne, actives.shoot_bolt, actives.shoot_stake, actives.sling_stone, actives.throw_axe, actives.throw_balls, actives.throw_javelin, actives.throw_spear | Bows, crossbows including goblin crossbow (shoot_stake), handgonne, slings, throwing axes/javelins, goblin bolas and throwing spear | Hit, miss, scatter and invalid range/ZOC; verify ammo/loaded before and after each native action, zero ammo, heavy bolt identity, and throwing spear vs shield/no shield. Firelance/Handgonne launch effects are also in the AoE row. / Попадание, промах, разброс, дальность/ЗК, заряженность и остаток боеприпасов, пустой боезапас, тяжёлый болт, копьё по щиту и без щита. |

Stock naming traps / Особенности ID: polehammer Batter is actives.batter,
warhammer Batter is actives.hammer; the sword and axe versions of Split are
different IDs. Hail/Cascade are single-target multiple hits, not AoE.
Fire Lance schedules an effect over multiple targets even though it does
not advertise the same IsAOE flag as Handgonne. Candidate tests must use the
underlying IDs and actual weapon, not one button title.
Два Batter и два Split нельзя считать одним действием. Hail/Cascade бьют
одну цель несколькими ударами; Fire Lance обрабатывает несколько целей
через отложенный эффект. Одной проверки имени кнопки недостаточно.

## Perks: 7 direct active grants, 43 other registered perks
## Перки: 7 отдельных активных умений и 43 прочих

config/perks.nut registers 50 perk scripts. Seven active-grant scripts in
skills/perks use onAdded/onRemoved; represent each active again from that
local actor's skill container rather than editing the remote roster.
Семь перков добавляют/убирают отдельное умение штатными onAdded/onRemoved.
Умение берём из текущего контейнера умений конкретного бойца.

| Perk ID -> active ID | Native case and paired witness / Штатный случай и проверка |
|---|---|
| perk.adrenaline -> actives.adrenaline | Once-per-use initiative/next-turn order, wait/end-turn gating. / Приоритет следующего хода и ограничения ожидания/завершения. |
| perk.recover -> actives.recover | Compare exact fatigue reduction, AP and no effect on another actor. / Снижение усталости, ОД и отсутствие влияния на чужого бойца. |
| perk.footwork -> actives.footwork | Native destination, rooted/blocked case and absence of an ordinary ZOC strike where stock bypasses it. / Клетка, удержание/блокировка, отсутствие обычной атаки ЗК при штатном обходе. |
| perk.indomitable -> actives.indomitable | Self buff, damage and displacement resistance, duration boundaries. / Усиление, сопротивление урону и смещению, срок. |
| perk.rotation -> actives.rotation | Resolve both actor identities before swap. Test occupied ally/enemy, root, and ally owned by the other player. Credit AP only to the activating owner; do not grant command of the other actor. / Обе личности при обмене клетками, союзник/противник, удержание и боец напарника; оплачивает инициатор, владение не меняется. |
| perk.rally_the_troops -> actives.rally_the_troops | Native eligible nearby actors, morale state and failed/successful rally; verify cross-role friendly targets. / Доступные соседние бойцы, мораль, успех/неудача и союзники обоих игроков. |
| perk.taunt -> actives.taunt | Valid enemy and immunity, target effect duration and actual next enemy decision. / Допустимый противник, иммунитет, время эффекта и следующее решение ИИ. |

Non-direct registrations / Не дают отдельной кнопки. All names in the
following rows are exact suffixes after perk. / Здесь точные суффиксы после
perk.; not assertions that each row has identical mechanics.

| Family / Группа | Exact perk suffixes / Суффиксы | Representative paired tests / Примеры тестов |
|---|---|---|
| Equipment, movement and proficiency / Экипировка, движение и профили оружия | bags_and_belts, pathfinder, quick_hands, shield_expert, brawny, duelist, mastery.mace, mastery.flail, mastery.hammer, mastery.axe, mastery.cleaver, mastery.sword, mastery.dagger, mastery.polearm, mastery.spear, mastery.crossbow, mastery.bow, mastery.throwing | Same kit with/without the relevant mastery: AP/fatigue/damage/range/status; slot and once-per-round Quick Hands, no free shield swap. / Один комплект с профилем и без, стоимость, дальность и статус; Quick Hands и смена щита. |
| Attack calculation, triggers and turn behavior / Расчёт атаки, триггеры и порядок хода | fast_adaption, crippling_strikes, coup_de_grace, bullseye, backstabber, relentless, reach_advantage, overwhelm, berserk, head_hunter, fearsome, killing_frenzy | Compare attack preview and actual damage; on miss/hit/kill status and AP only once. Check Head Hunter, Fearsome and Berserk through the next decision/turn. / Шанс и фактический урон, реакция на промах, удар и убийство; никаких двойных ОД. |
| Defense, morale, survivability / Защита, мораль и выживание | colossus, nine_lives, dodge, fortified_mind, hold_out, steel_brow, anticipation, lone_wolf, underdog, nimble, battle_forged | Health/armor head and body, adjacent conditions, HP floor/Nine Lives consumption, both client owners; compare appropriate state at reload/next battle. / Броня головы и тела, соседи, срабатывание Nine Lives один раз, загрузка. |
| Progression / Развитие | student, gifted | Local XP/stat and perk point differences persist with respective owner, not a tactical action ID; verify save/load. / Опыт, характеристики и очки перков остаются у их владельца. |

## Other item-granted active skills: 13 / Другие активные умения от вещей: 13

| Slot / Слот | Exact IDs and registration / ID и регистрация | Required stock lifecycle witness / Проверка жизненного цикла |
|---|---|---|
| Offhand tools / Инструменты во второй руке | actives.throw_net (throwing_net, reinforced_throwing_net); actives.throw_acid_flask, actives.throw_daze_bomb, actives.throw_fire_bomb, actives.throw_smoke_bomb, actives.throw_holy_water (matching item names in items/tools) | No action from a spare tool merely carried in a bag. Equip, use valid/invalid target, verify one actual used item and delayed tile/status/damage result. Regular/reinforced nets share an ID but have distinct source item data. / Из сумки само действие не появляется. Экипировать, проверить цель, ровно один расход и отложенный эффект; две сети имеют один ID, но разные предметы. |
| Bag-only direct usability / Использование непосредственно из сумки | actives.bandage_ally, actives.drink_antidote, actives.coat_with_poison, actives.coat_with_spider_poison (their accessory item scripts declare Bag; onPutIntoBag calls onEquip) | Add and remove from bag, two identical copies, use the correct instance, invalid target/conditions preserved, actual charge/garbage-removal and skill disappears only when its supplying copy is gone. Check bandage bleed removal and poison state on the equipped weapon; not a free stock-stash mutation. / Добавление/изъятие, две одинаковые вещи, расход нужной копии и удаление кнопки при исчезновении источника; проверять остановку кровотечения и яд на оружии. |
| Worn accessory / Надетый аксессуар | actives.release_falcon, actives.unleash_wardog (wardog/warhound), actives.unleash_wolf | Equip vs bag; confirm released/unleashed flag and no second activation; verify target tile, spawned animal identity, ownership/faction and save/load, not just an animation. / Аксессуар надет или убран, флаг однократного использования, клетка и настоящий призванный юнит с корректной стороной/сохранением. |

The mainhand faction/player banners grant the already-counted actives.impale.
Ordinary ammo/quivers have no separate active: attacks/reload consult the
actual loaded weapon and bound ammo. Universal actor abilities such as
breaking an ally free/waking an ally are not item grants; cover separately.
items.generic is a hidden non-active item-property hook, not a usable
ability. Standard banners also have a passive aura; compare this separately
from Impale.
Знамёна повторно используют actives.impale; у колчана нет отдельной кнопки.
Общие действия бойца, пассивная аура знамени и скрытый items.generic не
прибавляют активных умений в этой таблице.

## Integration and acceptance / Интеграция и зачёт тестов

- Provenance / Источник: weapon/accessory/shield skill creation occurs on
  equip, or specific Bag items on onPutIntoBag. Item.addSkill pins the item
  instance to the skill. Item.onUnequip and onRemovedFromBag clear the
  associated skills, and removal marks the item for stock garbage collection.
  Compare effective action availability after changing weapons, offhand, ammo,
  bag and accessory; don't copy the action catalogue into the other player's
  button strip. / Источник умения - реальный предмет и слот; при снятии
  штатный контейнер удаляет его умения. Не переносить кнопки напарнику.
- Identity / Личность: resolve live encounter, revision, owner, actor,
  local skill ID plus owning item slot/instance and target entity/tile; do
  not trust raw peer script path, offered AP, remote item instance or index
  from an old UI. The host resolves the same stock prerequisites on its
  authoritative reconstruction; only the actor's current owner may initiate
  the action. Allied or hostile effects on the other actor are allowed only
  as stock permits. / Проверять бой, ревизию, владельца и бойца, источник
  действия и цель. Старый индекс, путь к скрипту и заявленная цена в ОД не
  являются полномочием.
- Execution / Выполнение: verify valid and invalid actions, duplicate/replay
  rejection, one native charge, action/sub-action order, precise actor/target
  state after the last callback, pause/phase transition, and cold restart for
  persisted changes. A passed animation does not prove stock damage, exact
  bag removal, or a reaction. / Сверять результат после последнего
  отложенного эффекта; анимация не доказывает списание, урон или реакцию.
- Coverage / Покрытие: for every exact ID, at least one valid stock attempt
  and one gated/ownership refusal; use the table's family regressions for
  edge cases in both directions. Run host and guest roles with deliberately
  different items, perks, ammo and AP; cross-role UI clicks cannot
  invoke an absent skill or spend partner's resources. Record both expected
  local AP/fatigue/morale/equipment/skill snapshots and same shared tactical
  outcome. / Для каждого ID положительный и отклонённый сценарий, семейные
  крайние случаи, разные наборы двух отрядов и проверка в обе стороны.


## Recent paired runtime witnesses / Недавние проверки на двух клиентах

These are isolated tests on one Windows PC, not release or physical-LAN certification. / Это изолированные тесты на одном ПК, не проверка релизной сборки или сети между двумя ПК.

| ID | Подтверждено / Witnessed | Не подтверждено этим тестом / Not covered |
| --- | --- | --- |
| `actives.riposte` | Штатный ответный удар: 120→75 ОЗ, итог 21532 / Native counterattack: 120→75 HP, result 21532 | Реакция гостя и другие условия активации / Guest-authored reaction and other triggers |
| `actives.drink_antidote` | Снятие яда, иммунитет, расход предмета, итог 52839 / Removed poison, applied immunity, consumed the item, result 52839 | Повторное заражение после истечения иммунитета / Re-exposure after expiry |
| `actives.lash` | Броня головы 170→128, здоровье и корпус не изменились, итог 57467 / Head armor struck, result 57467 | Отдельная проверка морали / Separate morale test |
| `actives.batter` (polehammer) | Броня корпуса 150→34, ОЗ 50→22, итог 45300 / Body armor and HP loss, result 45300 | Промах и удар через две клетки / Miss and 2-tile reach |
| `actives.decapitate` | Несмертельный удар: броня корпуса 150→98, ОЗ 50→41, итог 1860 / Nonlethal hit, result 1860 | Смертельный эффект и бонус по раненой цели / Fatality and wounded-target bonus |
| `actives.bash` (AI) | Совпали штатные броски и урон 12 и 41, итог 26332 / Rolls and 12/41 HP damage matched, result 26332 | Прежний редкий рассинхрон на 140-м шаге не воспроизвёлся / Earlier epoch-140 mismatch not reproduced |
| `actives.indomitable` | В изолированном повторе под эффектом 20→10 расчётный урон, броня 13,75→6,875 до округления, фактически −6 брони и 0 ОЗ; оба сохранили итог 59735 / Effective damage halved during a native hit; both saved 59735 | Иммунитеты к оглушению и отбрасыванию, истечение эффекта и оба автора отдельно не проверены / Stun/knockback immunity, expiry, and both owners not established |
| `actives.decapitate` (fatality) | Штатное смертельное действие по цели с 1 ОЗ: 1→−24 ОЗ, фатальный эффект и сохранение 48715 совпали / Native fatality, 1→−24 HP, identical result 48715 | Поведение на других типах целей и отдельная проверка бонуса по раненым / Other target types and isolated wounded-target bonus |
