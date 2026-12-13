# Combat design — draft balance v1
## Resolution pipeline
Action validation → range/direction/hitbox → attack scaling → skill multiplier → strike quality → elemental/type resistance → active defense → armor/resistance rating → barrier → HP and effects → combat event. All actors share the same resolver. Multi-type damage should be resolved per component; exact split rules TBD. Server authoritative later.
## Weapon scaling
Weights below are prototype defaults, sum to 1. Attack=(weapon power + weighted effective attributes)*(1+mastery/200). Skill raw=attack*skill multiplier+flat bonus.
| Weapon | Weights |
|---|---|
| Muay | PWR .5 SPD .2 DEX .2 INS .1 |
| Single sword | PWR .5 DEX .3 FOC .1 INS .1 |
| Dual sword | DEX .35 SPD .3 PWR .25 INS .1 |
| Two-handed sword | PWR .7 END .2 DEX .1 |
| Spear/lance | PWR .4 DEX .3 FOC .2 INS .1 |
| Bow | FOC .4 DEX .3 INS .2 PWR .1 |
| Firearm | FOC .5 DEX .2 INS .2 KNO .1 |
| Cannon | KNO .4 FOC .3 DEX .2 PWR .1 |
| Arcane | MND .5 KNO .3 FOC .2 |
| Healing | MND .4 KNO .4 FOC .2 |
Damage types: slash, pierce, impact, blast, arcane, spiritual. Elements independent: neutral, earth (ปฐวี), water (อาโป), fire (เตโช), wind (วาโย), divine (เทวะ), occult (อาถรรพ์). Example skill multipliers: basic 1, หมัดวานร 1.3, จระเข้ฟาดหาง 1.8, ดาบวายุ 1.5, ดาบผ่าปฐพี 2.8, ศรอาคม 2.2, อาคมอัคคี 2.5, คชสารสะเทือนปฐพี 4.5.
## Strike and defense
Glancing .5, normal 1, critical 1.5, weak point 1.75, perfect 2. Choose highest eligible quality, not multiplicative stacking. Hitbox miss/dodge yields zero. Low accuracy may cause glancing rather than random miss. Perfect from timing/combo/counter. Guard multiplier .6, shield .35, perfect parry 0 if parryable; mutually exclusive. Armor factor 200/(200+armor), nonnegative armor. Arcane/spiritual mitigation mapping and rating conversion TBD. Type resistance multiplier 1-r (draft r clamp -0.5..0.9). Damage=max(0, round(raw*quality*element*(1-r)*guard*armor_factor - barrier_absorbed)); barrier cannot absorb more than remaining damage. Decide rounding policy and multi-component barrier ordering before implementation. Poise separate from HP; break opens vulnerability window (demo +50% next hit, duration TBD). Avoid stacking with quality until policy agreed.
## Elements
Draft advantage cycle earth→water→fire→wind→earth; divine and occult mutually strong. Advantage 1.25, reverse .8, same .85, other/neutral 1. Fantasy rules, not historical doctrine. Reactions: fire+wind เพลิงวายุ, water+wind วังวนวารี, earth+water ธรณีโคลน, earth+fire เพลิงปฐพี, water+fire ม่านไอน้ำ, earth+wind พายุทราย, divine+occult ชำระอาถรรพ์. Internal cooldown, ownership and order TBD.
## Effects and resources
Burn, bleed, poison, slow, stagger, stun, fear, curse, seal, root, armor break, weaken. Each needs duration, stacks, refresh rules, immunity and removal. PvP repeated CC diminishing returns. HP, MP, STA, poise; class resources: Fighting Spirit (จิตนักรบ), Hunter Instinct (สัญชาตญาณพราน), Mystic Charge (พลังมนตรา), Life Essence (พลังปราณ), Mechanical Energy (พลังกลไก). No final generation/cost formulas.
## Timing
Windup, active, recovery, cooldown. Draft total action durations: fists .35–.6s, single sword .55–.85, dual .4–.65, two-handed .9–1.4, spear .75–1.1, bow .8–1.2, firearm 1.5–2.5, ordinary spell .8–2, advanced spell 2–4. Cap speed effects; avoid unreadable animations. PvE/PvP share engine, separate configuration. PvP tuning TBD.
## Skill data example
`warrior_crocodile_tail`: Thai จระเข้ฟาดหาง, mastery muay_thai, active, max level 10, impact/neutral, multiplier 1.8, poise damage 20, cost sta 15, mp 0 (resource IDs hp/mp/sta), windup .3, active .15, recovery .4, cooldown 4, class level 5, mastery 15, area radius 2, knockback 2. Draft only.
