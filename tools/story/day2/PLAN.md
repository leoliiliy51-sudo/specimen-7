> 2026-12-14: every Rete session now happens INSIDE Cell 07 via the anteroom, with a
> 15-minute permitted stay counted by WARDEN (see ../ISOLATION_ROOM.md). The glass is
> where she sees him before entering and looks back after leaving.

# DAY 2 · 이름 — beat sheet (approved by the author 2026-12-12)

Date: 2XXX년 10월 4일 · 일요일 (weekend shift; the institute runs every day).
Weather: rain all night, stops around 8; wet streets, low grey sky, clears to a cold
evening. Target length ≈ Day 1 (≈ 700–850 lines total, ≈ 90–110 per part).

## Canon carried from Day 1 (read tools/story/day1/BIBLE.md + the .src files)
- MC: neutral self-insert (no fixed feelings; facts + choices). Pronoun tokens only.
- Rete: polite soft 존댓말, slightly archaic; calls MC {mc_ad}. Cannot lie. Yandere is
  OPEN now ("조금 더 노골적으로"): he admits No. 6, he reads her journal, he threatens
  people near her — always calm and polite, never shouting. Design: white hair fading to
  pink, magenta eyes, black tear-track lines, too-long smile, restraint jacket with
  untied long sleeves, long white fingers. Left thumb scar like hers.
- WARDEN: system voice. B2-07 = Rete's terminal line; messages appear as
  `[i]B2-07: …[/i]` on her wrist terminal.
- Graves: 하게체, cold. Seth: showman, calls her {mc_seth}; tell = a pocket-watch hand
  ticks one step BACK when he lies; tailcoat, many watches on his waistcoat (one
  engraved "R" — mention only as "R" seen in passing, no explanation).
- Rules: 1st rule = never tell the specimen your name. "Don't believe the specimen" is
  Graves's ADVICE. 3rd rule = no B2 visits at night. 관찰 기록 = institute log;
  관찰 일지/일지 = her private notebook only.
- Day 1 ended ~04:00: B2-07 message "서랍에 넣으셨군요. 열쇠는 하나뿐이지요." Drawer locked,
  key in her hand. Rete has her bitten pen. No. 6 died 12:07 Day 1.

## HOW HE KNOWS (author's choice): WARDEN staff-housing sensors
Staff housing is institute property. Room 707 has a ceiling "사택 관리 단말" (smoke/
climate unit with a pin-hole lens and a tiny status light). WARDEN grants Rete's
requests ("WARDEN은 제 부탁을 들어줍니다. 사택도, 연구소의 건물이니까요."). The WARDEN log
(Part 6) shows: `B2-07 요청: 사택 707 환경 센서 열람 — 승인` stamped every morning 06:30
and every night, since the day she was hired (before she moved in? no: since her
move-in date three days ago). He saw her write and lock the drawer; he read the
journal pages when she held them up under the desk lamp.

## Variables (declare in project.godot; parts use these exact names)
- d2.lens: 0 covered / 1 left / 2 asked WARDEN
- d2.comb: 1 combed his hair / 0 only handed the comb
- d2.signed: 1 signed the blood-draw consent / 0 postponed
- d2.box: 1 took the music box / 0 refused
- q2.name, q2.note, q2.six, q2.pred, q2.pen, q2.why (question flags, 0/1)
- reuse: affection_rete, seth_trust, suspicion, truth, research, asked, seth_dinner
- journal.d2_rete / d2_kept / d2_song / d2_note (Journal.DAYS[2])
- Day 1 journal answers are readable: journal.d1_rete etc. = choice id or "x".

## IDs
Lines `d2p<part>_<nnn>` (001…), choices `d2p<part>_c<NN>`. Part 0 doesn't exist.
Background files: bg_lodging (707), bg_lobby, bg_lab_day, bg_lab_night, bg_study, "" (black).
Expressions: rete smile/blank/sad/blush/eerie; seth smile/sly/grin/blank/serious;
graves blank/displeased; char_warden (no portrait).

## Parts
1. **01_dawn** (707, 04:00→07:30). Cannot sleep. Searches the room; finds the ceiling
   unit, pin-hole lens, status light blinking green once every 7 seconds. Choice
   d2.lens: cover it with tape / leave it / ask WARDEN via wrist terminal (WARDEN:
   "사택 관리 단말은 화재 및 환경 감지용입니다. 영상 저장 기능은 없습니다." — true:
   it doesn't STORE). Morning: B2-07 message `좋은 아침입니다, {mc_ad}. 비는 여덟 시에
   그칩니다.` Mrs May briefly (Sunday, umbrella). Tram (wet). Starts with
   `do Stage.day_card(2)` after a short cold open. Ends entering B2.
2. **02_morning_glass** (bg_lab_day). Rete greets; quotes HER Day 1 journal lines back
   verbatim (branch on journal.d1_rete / d1_kept / d1_dream / d1_note; if "x":
   "어젯밤에는, 적지 않으신 줄이 있었지요. 왜 적지 않으셨어요?"). Choice: "내 일지를
   읽었어요?" → "네." He explains WARDEN/sensors calmly; if d2.lens==0 he adds
   "테이프는 오늘 밤에도 붙여 두셔도 괜찮습니다. 소리는, 남으니까요." Choice: angry /
   ask why / silently record it. He returns nothing; he is writing with HER pen.
3. **03_comb** (care). Grooming order from the care sheet: hair. She takes the comb
   into the cell (15-minute stay); choice d2.comb: sit on the stool behind him and comb
   his hair herself (he counts strokes; at the 1:00 warning "방해하지 마, WARDEN") /
   hand him the comb only. The comb comes back with one of HER long hairs wound neatly round
   its teeth: he found it on the tray yesterday and kept it overnight; he gives it
   back, "하룻밤 빌렸습니다." Creepy-sweet.
4. **04_questions** (label questions2; 3 questions from a menu of up to 8, like Day 1):
   "이름이 뭐예요?" → "{mc_ad}께서 지어 주셨던 이름은, {mc_ad}께서 기억해 내셔야
   의미가 있습니다." (truth+1) / "그 노래의 끝을 알아요?" → he knows only six notes;
   she hums six — on the seventh she half-hums a falling half-step and the observation
   lights flicker once; his heart rate spikes; he asks her NOT to finish it here
   ("아직은, 안 됩니다.") / "6호는 정말 당신이…" → he answers plainly, yes, describes
   it gently (he pressed his palm to the wall; it stopped) / "왜 나예요?" → "열두 해 전에,
   {mc_ad}께서 먼저 저를 고르셨으니까요." / "내 볼펜, 돌려줘요" → he refuses
   politely: "어제 대답하지 않으셨지요. 대답하지 않으신 건, 허락으로 알겠습니다." He has
   been writing with it; the page he holds up says only "{mc_ad}" over and over / "전임자의 기록, 봤어요?" (sealed) / "밤에 뭐 해요?" → "{mc_ad}의
   숨소리를 듣습니다. 일곱 시간 십이 분." Keep tokens/particles right.
5. **05_graves** (bg_lobby then bg_study, ~13:00). Graves: tomorrow (Day 3) is her
   "정규직 심사"; procedure: a blood draw from No. 7 by machine at 02:00 on Day 3 night
   (she doesn't perform it). He needs the assigned researcher's consent signature.
   Choice d2.signed: sign / postpone ("내일 아침까지"). Graves notices the comb
   or a long white hair on her sleeve; warns: "이름은 손잡이 같은 거야" style line
   once more (keep 하게체). He touches nothing this time — stands too close, then
   leaves. Truth/research/suspicion updates.
6. **06_log** (bg_study, afternoon). Reviewing footage/logs. WARDEN log reveals the
   sensor requests (exact stamp format above), 06:30 and 22:00 daily + one at 04:02
   today. She can choose: report it to Graves (suspicion+, research+) / delete the
   line from her view only / leave it. Also: the footage shows Rete standing at the
   glass facing the lift for 3 h 12 min after she left yesterday; at 22:51 he turned
   toward her empty chair and spoke one word with no audio (lip shape = two syllables;
   keep unexplained). Rain has stopped; cold clear evening.
7. **07_seth_musicbox** (if seth_dinner==1: dinner at a harbour restaurant; else Seth
   waits under the lobby awning at 18:00). Seth shows the brass music box from the
   show. It plays six rising notes and loops. She hums — the seventh note sinks a
   half step — and one watch on his waistcoat STOPS (not ticks back: stops). He is
   delighted and uneasy at once. He offers it: big choice d2.box: take it in her hand /
   refuse. Truth piece: "오르골은 원래, {mc_seth}의 노래를 담고 있었어요" (he says it
   half-joking; his tell does NOT tick back = true). If she took it: it is warm.
   Seth smells Rete on her ("지하 냄새가 나네요"). seth_trust updates.
8. **08_night** (707). She comes home; the ceiling light status: if covered, the tape
   has been neatly peeled and folded on her desk… NO — keep it subtler: the tape is
   still there but the light now blinks behind it. If d2.box==1 the music box on the
   desk plays one note by itself at 23:00. Then her journal (Journal.open(2); fields
   rete / kept / song / note; 3–4 options each + skip "x"; options must read as diary
   lines). Then a short NVL page: **Rete's diary, Day 2** (his voice, [i]…[/i], quotes
   one line she wrote tonight via branches on journal.d2_*; mentions the comb/hair,
   Seth jealousy if seth_dinner==1 or d2.box==1, Graves's consent if d2.signed==1:
   "내일 밤, 제 피를 뽑는 데 {mc_ad}께서 서명하셨다. 괜찮다. {mc_ad}의 이름이 적힌
   종이라면, 무엇이든."). End: B2-07 message about tomorrow: `내일은 세 번째 밤입니다.
   오지 마십시오.` (Day 3 hook) → `[background arg="" fade="1.0" wait="true"]`
   `do Stage.end_card(2)` `[end_timeline]`.

## Style
Korean is the source. Every `#id:` line needs `@en` and `@ja` directly after
(choices too). Curly quotes only. Same NVL/ADV conventions as Day 1 (look at Day 1
parts for `do Stage.nvl(true)`, `do Stage.nvl_page()`, join/leave syntax, waits).
Keep the neutral-MC policy, but the PLAYER's choices can be bold.

## 2026-12-20 — bedroom scene restaged (author's request)
- Rete is hiding **under her covers** when she goes to bed just before 03:00. She lifts the
  covers and finds him lying on his back in her bed, one arm behind his head, far too relaxed (cg_02, author's art).
  "…들켰네요. 이불이 차가울까 봐, 먼저 데워 두려고 했는데." / "나가라고 하시면, 나갈게요."
- Choice "…나가요." → he slides out at once and kneels by the bed (d2p8_503–504); the rest
  (pen, hand-hold consent, 03:41 log, hair on the pillow) is unchanged.
- cg_02 shows from the reveal through the first choice; each branch returns to the room and the sprite.
