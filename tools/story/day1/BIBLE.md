# Day 1 — story bible & outline (for writers)

Target: **one hour of reading on the main path** (≈ 13,000–15,000 English words,
≈ 1,300 text lines). Each part below targets **1,600–1,900 English words on the
path a player actually reads** (≈ 140–170 `#id` lines incl. branches). Korean is
the source text; every `#id` line is followed by `@en` and `@ja`.

## Setting
- Year **2XXX** (always written with the X's). Near-future port city **Ashford**,
  foggy, wet. Tech is grounded and only a little ahead of today: wrist
  terminals, tablets, keycards, scanners, cameras everywhere, self-driving trams.
- **Ashford Institute of Life Sciences** (애쉬포드 생명과학연구소). Basement 2 =
  **B2 Observation Ward**: a white corridor of specimen tanks and one glass cell,
  **CELL 07**. An observation room with a console looks into the cell through a
  thick glass wall; a small **anteroom** (전실) with two doors leads inside. The MC
  **goes into the cell for every session** (observation, meals, questions, vitals);
  each stay is limited to **15 minutes**, counted by WARDEN (warnings at 1:00 /
  0:30, the inner door opens at 0:00). The glass is where she watches him before
  going in and looks back at him after leaving. The old feeding hatch is not used.
  Red emergency lights at night. Cameras record everything. See ../ISOLATION_ROOM.md.
- **WARDEN** (`char_warden`): the ward's management AI. Calm, polite, literal,
  slightly uncanny. Speaks in short system phrasing (“확인했습니다.”, “기록합니다.”).
  It is NOT a villain on Day 1; it is a quiet witness that notices odd data.
- The **Miracle Elixir Show** (기적의 비약쇼): a travelling show that came three
  months ago with a battered trailer and a violet tent. After it left, children
  fell ill with the **Show Fever** (쇼의 열병): high fever, no cause any scanner
  can find.

## Characters (voice rules)
- **MC** — researcher, default name `{mc_name}` (엘리노어). Newly assigned, the only
  person cleared for B2 from today. Practical, quietly stubborn, lives alone,
  scientist's habit of noting things. She has **no memory of a certain summer
  twelve years ago in her home village** (she doesn't dwell on it; only small
  hints: a smell of rain, a tune, a scar on her palm she can't explain).
  Narration is first person, past tense, Korean literary register (…했다).
- **Specimen No. 7** (`char_rete`; his name *Rete* is NOT revealed on Day 1 —
  the speaker shows “표본 7호”). Tall, pale, long tangled white hair fading to pale pink at the ends, magenta
  eyes: black sclera with magenta irises; a too-wide smile, long white fingers. When sad he cries
  thin magenta tears (sprite rete_sad).
  Wears a white restraint jacket with long untied sleeves, dark blue-black straps
  shaped like a spine and ribs, a collar buckled to the chin, arm bands; dark
  trousers, black shoes. (Design: the author’s sheet, 2026-12-08.) **Cannot lie. Cannot die.** Has loved the MC since she was a child
  twelve years ago; **sold himself to the institute to be near her** (only hinted).
  Speech: soft, formal 존댓말 (…습니다/…세요), calls her **“아가씨”** (en “my lady”,
  ja “お嬢様”). Never says anything false; dodges with silence or
  “그건 지금 말씀드릴 수 없습니다.” Watches her constantly, remembers every detail
  of her, unsettlingly calm. Tender and eerie in the same breath. Expressions:
  smile, blank, sad, blush, surprised, eerie.
- **Seth** (`char_seth`): director of the Miracle Elixir Show, a **deal-making
  demon** in human disguise (Day 1: only hints — the horns read as a hat/ornament
  to her, his teeth look too sharp, no one else seems to notice him). White long
  hair, blue tailcoat with gold trim, heart brooch, many **antique pocket
  watches** on his waistcoat. Hides elixir bottles in his inner coat pocket.
  Theatrical, warm, charming, a salesman. **Tell: when he lies, one of his
  pocket-watch hands ticks one step backward** (narrate the tiny “틱—” sound).
  Calls the MC **“연구원 양”** (en “Miss Researcher”, ja “研究員のお嬢さん”).
  Day 1 secret not to reveal: the elixir is made from No. 7's blood; No. 7's
  immortality is a contract with Seth. Expressions: smile, sly, grin, blank, serious.
- **Director Graves** (`char_graves`): cold, clipped, hierarchical, sees No. 7 as
  property and data. Expressions: blank, displeased.

## Rules of the cell (Graves states them in part 3)
- Facility limit (Graves, then WARDEN): **one stay inside = 15 minutes**. When the
  count runs out WARDEN opens the inner door; overstays go to Graves. Rete always
  knows the exact seconds left and never asks her to break it.
1. Do not tell the specimen your name.
2. Three questions a day.
3. Do not enter the cell at night. (Day 1 night: WARDEN grants a 5-minute
   after-hours check, logged as an exception to rule 3.)
Advice, not a rule: do not believe what the specimen says. (Irony: he cannot lie.)
All sessions are recorded by WARDEN. If the specimen touches the researcher first,
an alarm sounds; he keeps a finger-joint gap unless she offers her hand.

## Tone
Gothic-romance yandere, slow-burn dread. **Observation, not violence**: no
cutting, no experiments on his body on Day 1. Creepiness comes from attention,
memory, stillness, knowing too much. Keep choices meaningful but Day 1 is
mostly linear; branches rejoin quickly.

## Variables (already declared; use `set {x} += 1`)
affection_rete, affection_seth, research, seth_trust, sibling, suspicion,
truth, q.hurt/q.how_long/q.alive/q.fever, asked, seth_dinner. You may add
new ones only by `set` at their first use (e.g. `set {care_touch} = 1`).

## Syntax (see existing parts)
- Narration: `text #id:X` then `@en …` `@ja …`. Speaker: `char_rete (smile): text #id:X`.
- Choices: `- text #id:X` + @en/@ja, then indented body lines (tab). Conditional:
  `- text | [if {q.hurt} == 0] [else="hide"] #id:X`.
- `join char_rete center` / `leave char_rete`, `[background arg="res://assets/bg/bg_….webp" fade="1.2" wait="true"]`
  (ALWAYS `wait="true"` on a fading background before text),
  `do Stage.nvl(true)` / `do Stage.nvl_page()` / `do Stage.nvl(false)` for full-screen narration,
  `do ScreenFX.…` effects as already used, `label x` / `jump x`.
- Curly quotes “ ” ‘ ’ only (no straight "). `{mc_name}` must appear the same number
  of times in ko/en/ja. Italics `[i]…[/i]` must match across languages.
- Backgrounds available: bg_lobby, bg_lodging, bg_lab_day, bg_lab_night, bg_study (+ "" for black).
- **IDs**: keep existing ids (d1n…, d1o…, d1c…) for lines you keep; new lines use
  `d1p<part>_<nnn>` and choices `d1p<part>_c<nn>` (e.g. d1p3_014, d1p3_c02).
  Labels must be prefixed by the part, e.g. `label p5_questions` — except the
  existing `questions` / `after_questions` labels, which stay.
- Japanese: natural modern Japanese; Rete = 丁寧語 with お嬢様; Seth playful.
  English: natural, literary, not stiff.

## Outline (beats to hit; expand freely within them)
1. **Prologue** (01_prologue) — NVL cold open in the dark: pencil scratching, his
   diary voice (“오늘, 그녀가 온다”), then exposition over the lobby: the show's
   arrival three months ago (sights, the music-box tune, the elixir queue, Seth
   on stage seen from afar), the fever spreading, Ashford's mood, the
   institute's announcement of a “living specimen that does not die” and the
   recruitment that the MC answered for Timmy's sake. End with the DAY card.
2. **Morning** (02_morning) — staff studio, 7F. Wake routine, rain, Timmy's fever
   (temperature on her wrist terminal), medicine that doesn't work, Timmy's chatter
   about the show (the music box tune, “the man with the clocks”), Timmy asks about
   the monster; existing choice (monster vs specimen). Small hint of her missing
   summer (the tune feels familiar). Leaving him with the neighbour/day nurse;
   commute on the self-driving tram through the fog, posters of the show peeling.
3. **Institute** (03_institute) — lobby security, keycard and staff registration
   (the existing name-entry line stays where it is), first exchange with WARDEN,
   Graves' office: contract terms, the predecessor who quit after three days (why?
   Graves won't say), the three rules + recording protocol, existing choice.
   Elevator down to B2, the tanks, WARDEN's corridor briefing.
4. **First meeting** (04_first_meeting) — the glass, first sight of him (already
   awake, standing as if he'd been waiting at exactly the spot she would stop),
   “좋은 아침입니다, 아가씨.” The hour of observation (vitals, stillness, he never
   blinks away). **Care time 1: feeding** through the hatch with a choice of how
   (push the tray and step back / watch him eat / say something) — expand into
   small moments (he eats only after she looks, he says what she ate for
   breakfast…). WARDEN notes his heart rate rises only when she speaks.
5. **Questions** (05_questions) — keep the question loop mechanic (3 of N) but
   add 1–2 new questions and richer answers + follow-ups; he answers truthfully,
   sometimes chillingly. Then **care time 2**: protocol asks her to take his
   pulse by hand through the hatch (first touch, his cold fingers, he holds still
   like a held breath) or to pass him a hairbrush/blanket — offer a choice. He
   asks one thing in return (not her name).
6. **Study** (06_study) — office, writing the observation log on the terminal
   (existing journal choice + more entries), reviewing WARDEN's camera logs:
   while she was out of the room he stood facing the door the entire time;
   Graves' brief check-in (displeased or approving depending on `research`);
   she looks up the predecessor's files — redacted.
7. **Seth & home** (07_seth_and_home) — leaving through the lobby: Seth, the
   showman, appears where he shouldn't be (no visitor pass, no one reacts).
   Existing pocket-watch tell; he knows Timmy's name; offers a free sample /
   a “deal” hinted, existing dinner choice, more banter and his tell on one more
   line. Tram home, Timmy evening scene: fever worse, he hums the tune, says a
   “white-haired man” waved to him in a dream (ambiguous: Seth or No. 7?). She
   realises she left her tablet in B2.
8. **Night** (08_night) — returning at night, WARDEN lets her in (“이 시간의 출입은
   기록됩니다”), red lights, the tablet beside the hatch and the unfamiliar paper
   notebook. NVL: read more diary pages spanning twelve years (the village, rain,
   a girl who didn't run from a bloody boy, the institute, counting days, today),
   keep the existing pages. He's awake. Final exchange, existing final choice,
   end card. Optional stinger after the end card is NOT needed.

Keep every existing line unless it conflicts; you may rephrase lightly.


## REVISION 2 — Timmy removed (authoritative; overrides anything above)
The MC has **no brother**. Timmy, `char_timmy`, the fever patches, the porridge,
the star drawing and every Timmy line are gone. She **lives alone** in Room 707
of the staff housing (still eerily prepared for her: the pale-pink lampshade, her
favourite colour; nothing she ever wrote down).

**Her motive is to recover her lost memory.** One summer when she was about ten
she vanished for three days and was found by the river in the rain, her left palm
cut, remembering nothing. Since then: the scar under her left thumb, an old silver
teardrop hairpin she doesn't know the origin of, a recurring dream of rain and a
river and a boy's voice, and a six-note tune she knows without knowing why.
- Three months ago the show came; from her window she heard its music box play
  **that** tune. Not long after, the institute posted a recruitment notice for a
  B2 specimen keeper. The notice's single blurred photo showed **the specimen's
  hand with the same scar under the left thumb**. She applied at 3 a.m.; accepted
  three minutes later, no interview.
- She keeps her motive secret from Graves (officially she applied for research
  and pay). Graves' contract offer: survive three days → permanent post and full
  access to the specimen's records.
- The Show Fever stays as the city's background horror (children ill, news counts,
  grieving parents at the gate, her old night-shift job testing samples that don't
  decay). She cares as a scientist and a person, but it is not her personal stake.
- Mrs May (메이 아주머니, Room 708, retired nurse) stays as a kindly neighbour who
  worries she lives alone and doesn't eat.
- Breakfast: she forced down half a slice of burnt toast and cold black coffee
  (alone — eats so as not to faint at work). He can tell: “탄 토스트 반쪽. 나머지는 버리셨지요.”
- Part 4 deduction that used Timmy's fever-patch wrapper: replace with another
  detail (e.g. she hummed the six-note tune in the lift; wet right shoulder from the tram).
- Part 5 his one question: **“오늘 아침, 무슨 꿈을 꾸셨습니까?”** She tells the rain/river/
  boy dream (`set {told_dream} = 1`) → he answers, unable to lie: “그건 꿈이 아닙니다.”
  Or she refuses → refusing is also an answer. (Replaces the Timmy-fever question;
  rename the variable told_fever → told_dream everywhere, incl. project.godot.)
- Part 6: instead of Timmy's message, at dusk she searches the archive for her home
  village and the date of her missing summer: the record exists, but those three
  days are marked “기록 손상”. 
- Part 7: Seth knows **her name and her village**, not Timmy's. His hinted deal:
  “잃어버린 사흘을 돌려드릴 수도 있지요. 값은… 아주 작은 것.” Keep his tells. Then the tram
  home, an evening alone (Mrs May at the door with soup; the tune she can't finish;
  the hairpin), and the realisation that the tablet was left in B2.
- Part 8 diary: remove “taught Timmy the constellations” and “moved here with Timmy”
  (→ she counted stars alone on a rooftop five years ago; moved here alone two years
  ago). Ending: instead of Timmy's fever dropping, back home she falls asleep and for
  the first time the dream goes one second further — a boy's bloodied hand holding
  hers, and a lemon sweet's taste — then she wakes, palm scar warm.
- Prologue: she did NOT take a child to the show. She heard the tune nightly from her
  window; on the last night she walked to the pier without deciding to; the showman
  on stage looked straight at her across the crowd and smiled as if they'd met.
  (Leave “asked everyone's names” but he asks hers.)

## Confirmed canon (approved by the author)
- The MC's mother is dead. She stiffened whenever the missing summer came up and
  never said who gave the MC the silver teardrop hairpin.
- The back of the hairpin's teardrop has a tiny seven-stroke scratch. It is a hook
  for Specimen No. 7's real name (Rete) — never explained on Day 1.
- The MC wakes from her recurring dream with the boy saying “울지 마. 나는 괜찮아.”;
  at the end of Day 1 the dream goes one second further (a bloodied small hand,
  a lemon sweet, the boy says a name she wakes before hearing).

## Hooks for Day 2 (approved by the author)
- **The seventh note.** The show's music box plays six rising notes and loops.
  No. 7 knows the tune only up to the sixth note — the child who sang it to him in
  the rain never knew what came next (Day 1, question “그 노래, 어디서 들었어요?”).
  Yet the MC half-knows a seventh note: six notes rising, then one sinking a half
  step (Day 1 parts 2 and 7; she can't bring herself to sing it). Where she heard
  the ending is a Day 2 mystery. Leave it unexplained until then; candidates to
  decide later: from Seth (the music box is his), or from somewhere inside her
  missing three days that No. 7 doesn't know about.
- Other open threads from Day 1: the seven-stroke scratch on the hairpin; Seth's
  offer to return the lost three days for “a very small price”; the predecessor R
  and his sealed records; Graves' unexplained contract with No. 7; the B2-07
  messages on her wrist terminal; the Show Fever samples that don't decay; the
  name the boy says in her dream.

## Player-chosen pronouns (REVISION 3 — authoritative)
At the very start of Day 1 WARDEN registers the keeper and the player picks
그녀 / 그 / 그것 (she / he / it) → `{mc_gender}` 0 / 1 / 2. Never write a gendered
word for the MC directly; use the tokens from autoload/pronouns.gd:
- `{mc_ad}` / `{mc_Ad}` — No. 7's address: 아가씨 / 도련님 / 당신 · my lady / young master / dear · お嬢様 / 坊ちゃま / あなた
- `{mc_seth}` / `{mc_Seth}` — Seth's address: 연구원 양 / 연구원 군 / 연구원님 · Miss / Mister / Researcher
- `{mc_she}` `{mc_She}` `{mc_her}` `{mc_His}`… — pronouns (ko 그녀/그/그것, ja 彼女/彼/それ)
- `{mc_child}` — 여자아이 / 남자아이 / 아이
- Korean particles after a token carry both forms: `{mc_she}(이)가`, `(은)는`, `(을)를`,
  `(과)와`, `(으)로`, bare `(이)` before 라고 etc. — fixed at display time.
English verb agreement needs no change (she/he/it are all singular). Avoid
other gendered words for the MC (woman, ma'am, 여자 연구원…).

## REVISION 4 — the private journal
- End of Day 1 (Part 8, after the dream): the MC writes her own journal at the desk in 707. Separate from the institute's observation records. The player picks each line; refusing leaves a scribbled-out line.
- Stored in Dialogic vars journal.d1_rete / d1_kept / d1_dream / d1_note = chosen choice id, or "x" if left unwritten. Rereadable from the quick menu (일지).
- Hook: the drawer has "only one key — at least, I believed so". Later Rete turns out to have been reading the journal and can quote it back (cannot lie, so he admits it if asked). A scribbled-out line is something he asks about: "왜 적지 않으셨어요?"

## REVISION 5 — Rete's yandere side, more open (author asked: "조금 더 노골적으로")
- Predecessor (new question q.pred): he came at dawn on day 3 and sat in "her" chair; Rete told him the truth — it's {mc_ad}'s seat. Claw marks on the armrest. He never came back.
- Pen: the MC leaves her pen on the tray at noon; at night it's beside the tablet, bitten. Rete asks to keep it.
- Smell: at night Rete smells Seth's clock oil and Graves's cologne (Graves put a hand on her left shoulder in Part 6, ~4 s). Smile drops; promise: whoever takes anything from her, he takes it back — "as I did with No. 6". (He has now admitted No. 6.)
- Leaving (end of Part 5): "If you don't come back — I will come and find you." He hasn't left the cell in three months, and he can't lie.
- Day 1 ending: B2-07 messages her terminal after she locks the journal: "You put it in the drawer. There's only one key, isn't there." The drawer is still locked; the key is in her hand. (How he knows: open for Day 2+.)

## DAY 2 (written 2026-12-12) — canon in tools/story/day2/PLAN.md
- Rete knows through WARDEN's staff-housing sensor in 707 (author's choice): movement/light, not stored video, not sound. Log: B2-07 requests at 06:30 and 22:00 daily since move-in (30 Sept) + 04:02 on Day 2.
- Day 1 → Day 2 is one continuous play: day1 ends with `jump day2/`.
- Day 2 ends with B2-07: "내일은 세 번째 밤입니다. 오지 마십시오." (Day 3 hook: the 02:00 machine blood draw; consent signed or postponed = d2.signed).

## REVISION 6 — prose style (2026-12-12)
All Day 1–2 prose rewritten to tools/story/STYLE.md ("as if a seasoned otome writer wrote it").
Rete speaks SOFTLY to the MC: gentle 해요체 by default; 합쇼체 only for solemn confession/promise/threat.
Cold and short with everyone else ("방해하지 마, WARDEN"). New prose must follow STYLE.md and pass
tools/story/check_rewrite.py.

## Revision 7 — Day 2 night visit (canon)
- 03:00–03:41, Day 2 night: Rete really enters 707 (WARDEN opens the staff-housing door). First time he leaves B2.
- The B2 glass door was never locked; he stayed because "that was where you would come".
- Flutter, no sexual content. He asks before touching; choice sets `d2.hand` (1 = held hands, scars met).
- He returns the dented pen; a pink-tipped white hair stays on the pillow. WARDEN log: 03:41 return confirmed, exits logged 1.

## REVISION 8 — Rete is a demon (author's decision, 2026-12-17; overrides the outline)
- **Rete was never human.** He is a **young demon that Seth caught** and kept chained
  behind the show's tent, bleeding him for the elixir (the elixir was demon blood from the
  start). Seth = a grown contract demon who lies (watch ticks back); Rete = a captured young
  demon who cannot lie to the one who named him. In the MC's dream he is "a boy" — a demon
  child in a boy's shape; keep "소년" wording.
- **The name binds.** Twelve years ago the ten-year-old MC gave the nameless demon the name
  **Rete**. A demon is bound to whoever names him: that is why he cannot lie to her, why he
  says she must remember the name herself (only then does it hold again), why Graves' rule 1
  forbids telling the specimen your name, and why "이름은 손잡이" is literal.
- **The first contract.** Seth was bleeding him until he would fade away. The MC begged Seth:
  "이 애가 사라지지 않게 해 주세요." Seth granted it; price = her three days of memory and the
  last note of the song. Result: Rete can never vanish/die, bound to his name, and his blood
  keeps feeding Seth's elixir. The clause she didn't understand lets Seth collect her remaining
  time later (unchanged).
- **TRUE ending:** the contract breaks (seventh note + calling "레테"); Rete stays a demon but is
  **free of Seth**, and lives happily with the MC. Replace the outline's last diary line
  ("내일은, 나도 늙을 수 있다") with one about freedom, e.g. "오늘, 처음으로 내 이름이 불렸다.
  이제 나를 묶는 건, 그 이름 하나뿐이다."
- Day 1–2 lines stay as written: the prologue (Seth on stage mouthing her name — he knows her as
  the child who made the deal), the dream boy, and Graves' "사람이었다면, 이라." (now literal).
- **Design canon (author, 2026-12-17): when Rete is angry, horns burst out of his head as smoke**
  (no solid horns otherwise). Use it rarely, only for real anger (someone takes something of
  hers, No. 6, Graves's hand on her shoulder, Seth's scent). Narrate it as smoke curling up
  into horn shapes and fading when he calms; others may not see it clearly at first. Contrast:
  Seth's horns are solid black and always there (read as a hat ornament by the MC).

## CG notes (author, 2026-12-20)
- The MC's hands are drawn **flat grey on purpose** (no skin tone, so any player can see
  themselves). They are bare hands, not gloves: never describe grey gloves in a CG scene.
- cg_01 "hands" (author's art): Day 1 part 5, bare-handed pulse branch (d1p5_c03) — after the
  pulse he lays his palm against hers (d1p5_510–514). Bright pink, hearts: a sweet beat.
  The Day 1 night palms (d1p8_075) stay text-only for now.
