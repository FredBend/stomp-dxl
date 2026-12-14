<h1 align="center"><img src="docs/images/logo.svg" alt="Stomp DXL" width="560"></h1>

**Unofficial** custom firmware for the **Line 6 HX Stomp XL** (firmware 3.80.0), not affiliated with or endorsed by
Line 6. *DXL* stands for deluxe XL. I am a guitarist and I made it for the stage: all eight footswitches usable as
effect switches, eight snapshots, and a Home screen that shows at a glance what every switch does and which snapshot is
playing.

You build it yourself from your own copy of the official firmware, in your browser on the
**[build page](https://fredbend.github.io/stomp-dxl/)** (nothing to install) or on your computer: this repository
contains no Line 6 code or data, and a built firmware must never be shared.

<p align="center"><a href="https://www.youtube.com/watch?v=RqUEuKNM_hM"><img src="https://img.youtube.com/vi/RqUEuKNM_hM/hqdefault.jpg" alt="Stomp DXL 2.1: the video" width="480"></a><br>
<a href="https://www.youtube.com/watch?v=RqUEuKNM_hM">▶ Watch the 2.1 video</a> · <a href="https://www.youtube.com/watch?v=inz-eTJ8VrI">the 2.0 video</a></p>

<p align="center"><img src="docs/images/board.jpg" alt="An HX Stomp XL running Stomp DXL, Play View on the screen" width="720"></p>

> **Version 2.1** (beta), for the HX Stomp XL firmware **3.80.0**. It runs daily on my own HX Stomp XL, on stage. It has
> not been tried on other units yet. See [What's new](#whats-new) and [Reading the screen](#reading-the-screen).

> [!WARNING]
> **Back up before you install.** Before installing Stomp DXL, make a full backup of your unit with HX Edit
> (File > Create Backup: presets, IRs and global settings) and keep the official firmware file
> (HX_Stomp_XL_v3.80.0_0x103966115.hxf), so that you can put your unit back exactly as it was. Read
> [Recovery](#recovery) first.
>
> **Presets saved with Stomp DXL may not behave the same on the official firmware** (see
> [Known limitations](#known-limitations)): keep your HX Edit backup if you may go back to it.
>
> **Bugs.** I have done my best to find and fix them, but I cannot guarantee that every bug or display glitch is gone,
> and I am not responsible for any that remain. Please report the ones you meet (see [Feedback](#feedback)).
>
> **Use at your own risk.** Stomp DXL is unofficial, experimental firmware, provided "as is", without warranty of
> any kind (GNU GPL v3, sections 15 and 16). Installing modified firmware may void your warranty. I accept no liability
> for any damage, loss of data, or other consequence of building, installing or using it.

## What's new

**2.1**
- **Hold on a switch cycling snapshots = the previous snapshot.** A press goes on to the next snapshot of the cycle,
  as before; a hold now goes back to the previous one. A **folded corner at the top left** of the box, in that
  snapshot's colour, shows where the hold leads (the corner at the top right keeps showing where the press leads). On
  such a switch the hold no longer toggles a virtual footswitch. See [Snapshots](#snapshots-folded-corners-and-the-band).
- **You can watch a hold coming, and cancel it.** While you hold a switch, its *virtual bar* fills up towards its new
  state (in Play View, the band fills with the colour of the snapshot to come); when the hold is reached, the bar empties
  again over the **Cancel Time**. Lift your foot while it empties: the hold acts. Keep holding until it is empty: nothing
  happens. Then **ON / OFF** (or **MAX / MIN**) blinks in the bar. See [Long press](#footswitches).
- **New setting: Cancel Time** (Off, or 1.0 to 5.0 s, 2.5 s by default; **Off**: no cancel, the hold acts as soon as
  the Hold Time is reached, as in 2.0), and the **Stomp DXL menu reordered**: the settings
  used most come first. Hold Time now reads from the shortest (left) to the longest (right).
- **Stomp DXL settings protected from HX Edit**: importing a preset with HX Edit used to put every Stomp DXL setting
  back to its default. They are kept now.
- **MIDI out, CC 69**: snapshots 5–8 now send values 4–7, as they are received (not tested with MIDI gear yet).
- **White snapshots** are really white now, on the boxes, the band and the corners.
- **Preset changes, and changes between snapshots 1–4 and 5–8**, repaint the whole screen: fewer flickers and black
  bits left on the boxes.
- After updating from 2.0, **Hold Time** comes back once to its default, 1.0 s: set it again.

**2.0**
- **Play View**: press **VIEW** on the Home screen for a stage view of the current snapshot, its name big on a tile in
  its colour (VIEW again goes on to the Edit view, as stock). See [Reading the screen](#reading-the-screen).
- **Footswitches cycling through snapshots** (a Command Center Snapshot command whose value differs from one snapshot
  to the next, e.g. 1 → 2 → 3 → 1): the LED and the box now show the snapshot **playing** when that switch called it,
  lit, instead of the one it will call next; a **folded corner** at the top right of the box marks such a switch, in
  the colour of the snapshot it will call next, and in Play View **dots** show where you are in its cycle.
- **Snapshot boxes**: a **camera** with the snapshot's number, big in Play View, small with the snapshot's name in the
  normal view; **lit** when that snapshot is playing (white, or near black on a light colour), **grey** otherwise, as a block's name when it is off.
- **Long press**: a ***virtual bar*** at the foot of a box, in the colour of the effect, marks a switch whose hold toggles a
  virtual footswitch (FS9–FS14), and shows its **state at all times**, like an LED: the effect's colour inside a white
  ring when the effect is on (or the parameter at its Max), black inside a ring of its colour when off (or at its Min).
  The box's name moves up to make room. After a hold the *virtual bar* changes at once, and the switch's LED blinks five times.
- **Chain Row** setting (Stomp DXL): the signal chain is **off by default**, for **taller boxes**. Turn it on to see the whole signal chain; the virtual footswitches' states show on their bars either way.
- The **normal Home screen** is back to the stock look at the top: Line 6's own snapshot icon (the coloured badge and bar
  are gone). The **tempo** (*HXtra's BPM display*, not part of Line 6's firmware) stays **at the top left**, in every view.
- Fixes: a freeze when changing preset during a long press's confirmation; black bits left on boxes next to the one
  repainted.

**1.1**
- Switching between a snapshot 1–4 and a snapshot 5–8 no longer flickers, and the blocks' on/off show at once.
- Footswitches with a Command Center **Preset** command: the preset's number is centred in its box and the name fits
  inside it, on two lines.
- A long preset name no longer stays cut off after a preset change.
- The [build page](https://fredbend.github.io/stomp-dxl/) can now try the firmware from RAM without installing it, convert
  NAM captures, and explains how to load them, how to recover, and more.

**1.0**: first public version.

## Why

These choices come from my way of using the Stomp XL, which may well be yours too:

- I play in **Stomp footswitch mode only**, with my **snapshots assigned to footswitches through the Command Center**,
  alongside footswitches assigned to individual blocks.
- I **never use the MODE switch**: I even blocked it, so as not to hit it by accident.
- I hit **the bottom row** reliably; the top row is easier to miss with my big feet. On the XL, MODE and TAP sit side by
  side at the end of the bottom row: making them **assignable** gives me two more switches, right where my foot lands
  best.

If you play differently, MODE can get its stock function back (see [Settings](#global-settings--stomp-dxl)).

## Features

### Footswitches

- **MODE becomes FS7**: an effect / Command Center switch like FS1–FS6. **Holding** it opens the next footswitch mode,
  as MODE did. Or, in the settings, MODE keeps its stock function on a press. Or MODE can be **turned off entirely**: set
  **FS7 Hold** to FS15, and its hold toggles a virtual footswitch instead of changing the footswitch mode.
- **TAP becomes FS8 as well as Tap Tempo**: a press toggles FS8's blocks at once; a second press within 1.5 s undoes it
  and the presses tap the tempo; holding opens the tuner, as before. Its LED keeps blinking the tempo, in the colour of
  FS8's blocks. **Ideal for a delay**: put your delay on FS8, and the same switch turns it on and off and taps its
  tempo (with the delay synced to the tempo, Sync on a note value). The tap and the tuner can be turned off too, each on
  its own: **TAP in Stomp** Off (no tap in Stomp mode), **FS8 Hold** set to FS16 (its hold toggles a virtual footswitch
  instead of opening the tuner).
- **Long press**: holding FS1–FS6 toggles **virtual footswitches FS9–FS14** (MIDI CC 20–25): give a block
  *Bypass Assign > MIDI In* CC 20–25 and it follows that hold. The Bypass Assign menu shows them as FS9–FS14. A switch
  with a looper or momentary blocks keeps its stock behaviour (no hold). *Ported from HXtra's long press* (FS1–FS5 to
  FS6–FS10 on the HX Stomp), extended to the XL's six switches. In the settings, FS7 and FS8 can have theirs too,
  **FS15** and **FS16** (CC 26, 27), in place of their MODE and tuner holds. The hold takes 1 s, as stock, or less
  with the **Hold Time** setting (0.6 s is a good start). A switch with a long press acts on its **release**, not as
  soon as you press: it has to tell a press from a hold.
  **The hold acts on the release too, and can be cancelled.** While you hold, the *virtual bar* fills up; once the
  Hold Time is reached it empties again, a grey bar going back, over the **Cancel Time** (2.5 s by default, 1 to 5 s in
  the settings). Lift your foot before it is empty: the hold acts at that moment, which lets you time it with the music.
  Keep holding until it is empty: nothing happens, the hold is cancelled.
  Rather not time your release? Set **Cancel Time** to **Off**: the hold then acts as soon as the Hold Time is reached,
  while your foot is still down, and cannot be cancelled.
  **A switch cycling snapshots** (below) uses its hold differently: the hold goes back to the **previous snapshot**
  of its cycle, with the same fill and cancel on the Play View band.
  **Assigning them**: on the unit, the Bypass Assign and Controller Assign menus list FS9–FS16 by name. HX Edit does
  not list them, but a block's bypass or a parameter can still be given to one there, less handily: choose **MIDI CC**
  and type its number (FS9–FS14: CC 20–25; FS15, FS16: CC 26, 27).
  **Keep each virtual footswitch to one block**: its bypass, or one or more of its parameters. We strongly advise
  against using a hold like a snapshot, with changes across several blocks: the bar takes the colour of only one of
  them, so on stage you can no longer tell what is on and what is off. For a whole new sound, use a snapshot.
  Two settings of one block under one foot, for example an **octaver**: a pitch block with its lower octave only;
  held, its upper octave comes in too.

### Home screen (Stomp mode)

See also [Reading the screen](#reading-the-screen): what each mark on the boxes means.


- **Eight boxes in two rows of four**: FS1 FS2 FS3 FS7 on top, FS4 FS5 FS6 FS8 below.

  On the unit the switches are three on top and five below, MODE and TAP side by side at the end of the bottom row.
  The screen does not copy that: five boxes across would leave about five characters a line, and a wide empty space on
  the top row. Instead FS1–FS6 keep their row and order, and the two switches Stomp DXL adds, MODE (FS7) and
  TAP (FS8), always make the right-hand column: one place to look for them, every time.
- **The signal chain** between the preset name and the boxes, in the style of the HX Stomp's Home screen (blocks, input
  and output, parallel paths): it shows every block's on/off, including blocks on no switch. It is **off by default**
  (the HX Stomp XL never had it), for taller boxes, and we suggest leaving it off to get the most out of Play View; turn
  it on in the settings.
- **Tempo** (BPM) at the top left in every view (*HXtra's BPM display*), the preset number, the preset name (a long name
  switches to a smaller font rather than losing letters) and Line 6's snapshot icon. The *edited* marker sits beside the
  preset number.
- **Play View** (press **VIEW**): the current snapshot's name big on a tile in its colour, with its number in the camera;
  the preset's number and name stay on the top line. The two views share the work: the normal view gives each block's
  **full model name** at a glance (*Triangle Fuzz*, *Simple Delay*), to set up; Play View gives **short names**, to play:
  a block's own label from HX Edit if it has one, else a short code for its model (*FUZZ*, *CH*, *PIT*), else its
  category (*DLY*, *MOD*, *AMP*). A one-line name of 5 characters at most gets a bigger bold font. Snapshot boxes keep
  the snapshot's name, which tells a whole sound.
- **FS7 and FS8 can call snapshots too** (a Command Center Snapshot command): their box then shows that snapshot's
  name and colour, as FS1–FS6's snapshot boxes do. With a Next / Previous command, it reads *SNAP ▲* / *SNAP ▼*.

**Tip for the stage: Play View, Chain Row Off, short labels.** Play View with the chain row off gives the tallest boxes
and the biggest names, and shows only what matters while playing (see [Reading the screen](#reading-the-screen)). Play View already shortens every block's name. To pick your own, give the switch a
custom label in HX Edit: it shows in Play View in place of the code (the normal view keeps the model's name). **For a
block, 4 characters at most** (*FUZZ*, *OD*, *DLY*, *OCT*): the biggest font, readable from where you stand. Capitals
match the codes and the bar's labels. For a snapshot, its name can be longer and in lower case (*Clean*, *Lead*,
*Fuzzy Mod*): it tells a whole sound. Pick names that tell the switches apart at a glance (not *DLY1* and *DLY2*): the
box's colour already shows the block's family (all delays share one colour), so the name only has to say which one it
is.

### Eight snapshots

Built on *HXtra's more snapshots* (a second bank of four snapshots, saved in the preset file). On the XL, the extra
snapshots are reached through Command Center commands rather than by pressing a lit snapshot switch again.

- Command Center **Snapshot** commands go up to **SNAP 8** (set on the unit; HX Edit offers 1–4 only). Snapshots 5–8 work like 1–4: names, colours, LEDs, the badge.
- **Saved in the preset**: snapshots 5–8 are stored in the preset file, and a preset reopens on the snapshot it was saved
  on, 1–8, at power-on and when you come back to it.
- In **Snapshot footswitch mode** the arrows step through 1–8; **MIDI CC 69** values 0–7 select snapshots 1–8; the preset
  list's snapshot knob goes 1–8.

### Borrowed from other projects

Several features come from two HX Stomp projects, ported here to the XL (their code adapted to the XL's firmware, by
the XL's own addresses):

- From [hx-stomp-nam-lite](https://github.com/nocaseguy/hx-stomp-nam-lite): **NAM A2 Lite** (Amp > NAM).
- From [HXtra](https://github.com/wisemandenny/hxtra):
  - the **DSP usage display**: each block's share in the Edit view, the total, each model's cost in the model browser;
  - the **Metronome** (Looper > Metronome);
  - the **BPM display**;
  - **long press** and its **virtual footswitches through MIDI CC** (above);
  - **more snapshots**: the second bank, saved in the preset, with the snapshot arrows and MIDI CC 69 reaching it (above);
  - the **Global Settings engine** the Stomp DXL section is built with (below).

As far as I know, the rest was made for this project: MODE and TAP as footswitches, the eight-box Home screen, Play View,
the marks for switches cycling snapshots and for long presses (folded corners, cycle dots, the hold's confirmation),
snapshots 5–8 through the Command Center, a preset reopening on its snapshot, the Stomp DXL settings. The signal chain on the Home screen follows the look of the stock HX Stomp's own Home screen. If you spot an
idea I have not credited, please tell me and I will fix it.

## Reading the screen

**More from eight switches.** The stock firmware already lets **one switch cycle through several snapshots** (a
Command Center Snapshot command set per snapshot), so a few switches reach them all and the others stay free for
**stomps**. But it was hard to follow on stage: the snapshot playing showed only as a number in the camera, with no
colour, and the cycling switch was never lit, since it always showed the next snapshot it would call. Stomp DXL confirms
the snapshot playing three times over: the cycling switch's **LED** lights up in its colour, its **box** lights up
too (fig. 4; a **folded corner** marks it as a cycling switch, fig. 6), and above all the **band** in Play View
(fig. 1) shows the snapshot's name big on its own bright colour, its number in the camera (fig. 2), with a dot for each
snapshot of the cycle (fig. 3).

<p align="center"><img src="docs/images/screen-v1-1.png" alt="Stomp DXL 1.1: snapshot 3 playing, nothing on the boxes says so" width="320"></p>

*Before, in Stomp DXL 1.1: snapshot 3 is playing, called by FS4 (the Clean box), yet nothing on the boxes says so. FS4's
box shows the snapshot it will call next, dim; only the number at the top right tells which snapshot is playing.*

**All these visual cues let you rely more on cycling snapshots from one switch**, which leaves more switches free
for stomps: assign your blocks to them, as usual. **And every switch can do double duty**: its hold toggles a **hidden second function**, a virtual footswitch, which controls another stomp or one or more
parameters of a block. That goes for FS1–FS6 out of the box, whether they hold a stomp or call a snapshot (a press for
the snapshot, a hold for the virtual footswitch), except a switch cycling snapshots, whose hold goes back to the
previous snapshot of the cycle; and for FS7 (MODE) and FS8 (TAP) once their hold is set to FS15 /
FS16 in [Global Settings > Stomp DXL](#global-settings--stomp-dxl), in place of the next mode and the tuner. Its
***virtual bar*** shows what each hold controls and where it stands (fig. 7 and 8).

*Fig. n* refers to the numbered marks on the pictures below: 1 to 8 on Play View, 9 and 10 on the normal view.
The marks show only when you use the matching feature: a preset that does not cycle snapshots on a switch, nor use
long presses, looks exactly like the stock screen. As stock, an *E* beside the preset number means the preset is
edited (not saved).

<p align="center"><img src="docs/images/screen-play-view.png" alt="Play View, Chain Row Off, with numbered marks" width="480"></p>

*Play View (Chain Row Off), snapshot 1 playing.*

1. **The band**: the snapshot playing, its name big on a tile in its colour.
2. Its **number**, in the camera.
3. **Cycle dots**: the snapshot playing belongs to a switch's cycle. One dot per snapshot of the cycle: the filled
   white one is playing, the rings show the others in their own colours.
4. A **snapshot box, lit**: its camera and number in white, this switch's snapshot is the one playing.
5. A **snapshot box, dim**: its camera and number in grey, as the name of a block that is off; its snapshot is not
   playing.
6. A **folded corner**: this switch cycles through several snapshots. The corner takes the colour of the snapshot it
   will call next (grey if that snapshot has no colour).
7. A ***virtual bar***, on / off: the hold turns a block on and off, here a distortion (DST), off.
8. A **gauge**: the hold moves a parameter of a block, here at its Min.

**On stage, I recommend playing in Play View with Chain Row Off**, as above: the tallest boxes and the biggest names, readable from
where you stand. With the two extra tiles and the virtual footswitches, the screen carries more than the stock one, and
every added text or line costs readability: Play View keeps only what you need while playing, with the name of the
snapshot playing big on its band (fig. 1). In [Global Settings > Stomp DXL](#global-settings--stomp-dxl), set **Stomp View** to Play (or keep
Both and press VIEW) and **Chain Row** to Off. For setting up, use the classic **Stomp Footswitch Mode** screen and the
**Edit View** (Line 6's official names).

<p align="center"><img src="docs/images/screen-normal.png" alt="Normal view, Chain Row Off, with numbered marks" width="280">
<img src="docs/images/screen-normal-chain.png" alt="Normal view, with the Chain Row" width="280">
<img src="docs/images/screen-play-view-chain.png" alt="Play View, with the Chain Row" width="280"></p>

*In this order: the normal view with Chain Row Off (marks 9 and 10), the normal view with the Chain Row, and Play View
with the Chain Row.*

**9.** Line 6's snapshot icon, with the number of the snapshot playing (stock).<br>
**10.** A **snapshot box** in the normal view: a small camera with the snapshot's number, its name below. White when
that snapshot is playing, grey otherwise.

### Snapshots: folded corners and the band

One switch, several snapshots (as stock), and now the screen tells you where you are in the cycle.

| Mark | Where | Meaning |
|---|---|---|
| Folded corner, **top right**, in the colour of the **next snapshot** (fig. 6) | a box | This switch **cycles through several snapshots**: its Command Center Snapshot command calls a different snapshot depending on the one playing. Its LED and box **light up** with the snapshot playing when this switch called it; otherwise they show, dim, the one it will call next. The corner always shows the colour of the snapshot that comes after the one the box shows (grey if that snapshot has no colour). (Stock, the switch always showed the next one, dim: it never lit.) |
| Folded corner, **top left**, in the colour of the **previous snapshot** | a box | This switch cycles through several snapshots, and its **hold** goes back to the previous one of the cycle (the corner's colour; grey if that snapshot has no colour). Hold it: the Play View band fills with that colour, then empties over the Cancel Time; lift your foot before it is empty to go there, keep holding to cancel. **A cycle of two snapshots** shows one corner only: the top right one when this switch's snapshot is playing (a press goes to the other one, a hold does nothing), the top left one otherwise (a hold reaches the other snapshot). |
| **Camera** with a number (fig. 4, 5, 10) | a snapshot box | The snapshot this switch calls (or is playing): big in Play View, small with the snapshot's name in the normal view. When it is the snapshot playing, it stands out in the ink its box's colour needs: **white** on a dark colour, **near black** on a light one (yellow, for example). **Grey** otherwise. |
| **The band** (fig. 1) | Play View (press **VIEW**), under the top line | The snapshot playing: its **name** big on a tile in its colour, its **number** in the camera on the right (fig. 2); the preset's number and name move to the top line. (In the normal view, the camera at the top right gives the snapshot's number, fig. 9.) |
| **Dots** (fig. 3) | the band, between the name and the camera | The snapshot playing belongs to a switch's cycle: one dot per snapshot of the cycle, each outlined in black, the **filled white one is the snapshot playing**, the others rings in their own colours. |

**Setting up a snapshot cycle on one switch.** In HX Edit's Command Center, give the switch a **Snapshot** command,
then set its value **in each snapshot of the cycle** (the Command Center keeps a value per snapshot): in snapshot 1 the
switch calls snapshot 2, in snapshot 2 it calls snapshot 3, and so on. **Close the loop**: in the last snapshot of the
cycle, set it to call the first one again (in snapshot 3, call snapshot 1). If a snapshot of the cycle is left without
that value, pressing the switch there does nothing more, and the cycle stops at that snapshot.
**Calls to snapshots 5–8 are set on the unit itself**: HX Edit does not offer them as a value. On the HX Stomp XL,
open its own Command Center (in the menu), pick the switch, and choose SNAP 5 to SNAP 8 there, in each snapshot
concerned. **Their names and colours can be edited in HX Edit**: first select one of the snapshots 5–8 on the unit;
HX Edit's snapshot menu then shows the names of snapshots 5–8, still numbered 1–4 there, and the changes you make apply
to snapshots 5–8.

<p align="center"><img src="docs/images/screen-cycle.png" alt="One switch cycling through three snapshots: Clean, Clean Mod, Clean M+D" width="840"></p>

*One switch (FS4), three snapshots, press after press: Clean (1) → Clean Mod (2) → Clean M+D (3), then back to Clean.*

1. The switch's box shows the snapshot playing, lit, and its corner announces the next one: turquoise for Clean Mod,
   green for Clean M+D, pink for Clean.
2. The dots follow the cycle: the filled white one moves along, the others keep their colours.

**The two corners: press and hold.** The corner at the top right shows where a **press** leads, the corner at the top
left where a **hold** leads (the previous snapshot of the cycle).

<p align="center"><img src="docs/images/screen-corners-3.jpg" alt="Snapshot 1 playing: FS4 cycles through three snapshots and shows both corners" width="400">
<img src="docs/images/screen-corners-2.jpg" alt="Snapshot 7 playing: FS5 cycles through two snapshots and shows its right corner only" width="400"></p>

*Left: Clean (1) is playing, called by FS4 (pink, lit). FS4 cycles through three snapshots: its right corner (lilac)
shows the next one, its left corner (green) the previous one, where a hold goes back. FS5 (7) and FS1 (4) each cycle
through two snapshots, and neither is playing: the box shows the snapshot a press calls, and the left corner only,
the other snapshot of the pair, reached by a hold (white for FS5).
Right: Lead (7) is playing, called by FS5 (orange, lit). In a cycle of two, the press and the hold would lead to the
same snapshot: FS5 shows its right corner only (white, the other snapshot), and its hold does nothing. FS4, not
playing, keeps both corners.*

### Virtual footswitches: the virtual bar

Every switch can do double duty: a press for what its box shows (a stomp, or a snapshot), a hold for its hidden
function. FS7 and FS8 too, once their hold is set to FS15 / FS16 in the settings.

**Holding** a switch toggles its virtual twin (FS1 → FS9 … FS6 → FS14; FS7 → FS15, FS8 → FS16 with their Hold set to
FS15 / FS16; see [Long press](#footswitches)). A ***virtual bar*** at the foot of its box (fig. 7 and 8) shows what the twin controls and where it
is; the box's name moves up above it. **While you hold**, the bar fills up towards its new state; once the Hold Time is
reached, it empties again (a grey bar going back) over the Cancel Time: lift your foot before it is empty and the hold
acts, keep holding and it is cancelled (with Cancel Time Off, it acts as soon as the bar is full). When it acts, **ON / OFF** (or **MAX / MIN**) blinks in the bar, and the switch's **LED blinks** to confirm: **bright** blinks when the
effect turned on (or its parameter went to Max), **dim** when it turned off (or to Min).

<p align="center"><img src="docs/images/screen-bars-onoff.png" alt="A virtual footswitch's bar: a distortion off, then on" width="640"></p>

*⑦ Under CH (a chorus), the hold turns a distortion block on and off: off (left: black, DST in the block's colour), then
on (right: the block's colour, a light band on top).*

<p align="center"><img src="docs/images/screen-bars-gauge.png" alt="A virtual footswitch's gauge: a pitch parameter at Min, then at Max" width="640"></p>

*⑧ Under OCT2, an octaver (a pitch block), the hold moves one of its parameters: at Min (left: only the left quarter
in colour), the lower octave alone; at Max (right: full), the lower and the upper octaves together.*

The *virtual bar* takes the **colour of the block** its virtual footswitch controls, and tells at a glance what that block is doing:

| The bar | Means |
|---|---|
| In the block's colour, with a light band on top, its **type** in letters (DST, DLY…) | the hold turns this block on and off: it is **on** |
| **Black**, its type in the block's colour (fig. 7) | the block is **off** |
| A **gauge** in the block's colour, **full** | the hold moves a parameter of this block: it is at **Max** |
| A **gauge**, only its **left quarter** in colour (fig. 8) | the parameter is at **Min** |
| The gauge **dimmed** (half the block's colour), no light band | the block whose parameter the hold moves is itself **off** (bypassed): the hold still changes the parameter, but you will not hear it until that block is turned on |

The type reads DST (Distortion), DYN (Dynamics), EQ, MOD (Modulation), DLY (Delay), RVB (Reverb), PIT (Pitch), SYN
(Synth), FLT (Filter), WAH, VOL (Volume), PAN, AMP, PRE (Preamp), CAB, IR, SND / RTN (Send / Return), LP (FX Loop), LPR
(Looper). It shows with Chain Row Off, and with Chain Row On under a box whose name fits on one line; under a two-line
name the bar is thinner and shows the colours and the gauge only (see [Known limitations](#known-limitations)).

## Global Settings > Stomp DXL

A Global Settings section of its own (the star icon), after Displays, built with *HXtra's Global Settings engine*:

<p align="center"><img src="docs/images/screen-menu.png" alt="Global Settings > Stomp DXL, first page" width="400"></p>

*The first page: ① **Stomp View** (Play View, the classic Stomp view, or both), ② **Chain Row** (the signal chain on the Home
screen). Turn the knobs under each setting to change it.*

| Setting | Values | |
|---|---|---|
| Stomp View | **Both** / Play / Classic | Stomp mode's Home screen: Play View only, the classic Stomp view only (VIEW then goes to Edit, as stock), or both, VIEW switching between them. |
| FS7 Hold | **Mode** / FS15 | With MODE Switch on HOLD: holding FS7 (the MODE footswitch) opens Preset Footswitch Mode, or toggles **virtual footswitch FS15** (MIDI CC 26). |
| FS8 Hold | **Tuner** / FS16 | Holding FS8 opens the tuner, or toggles **virtual footswitch FS16** (MIDI CC 27). With FS16, FS8 waits for its release to tell a press from a hold, unlike with Tuner, where it acts as soon as you press: its toggle and its tap come when you lift your foot, so tap the tempo on your releases. |
| Hold Time | 0.4 s / 0.5 s / 0.6 s / 0.8 s / **1.0 s** | How long FS1–FS8 are held for a hold: the virtual footswitches, and the stock holds too (tuner, looper undo, the next mode). 0.6 s makes the long press quick enough to use live. Touch actions (touching a footswitch cap) and the unit's buttons keep the stock 1 s. |
| Cancel Time | Off / 1.0 s to 5.0 s, by 0.5 s (**2.5 s**) | After the Hold Time, how long you have to lift your foot for the hold to act; held longer, it is cancelled. A longer time leaves more room to time a snapshot change with the music. Off: no cancel, the hold acts as soon as the Hold Time is reached. |
| Chain Row | **Off** / On | The signal chain on the Home screen (Stomp mode). Off: no chain, taller boxes. On: the chain above the boxes, shorter boxes. The virtual footswitches' states show on their bars either way. |
| MODE Switch | **HOLD** / PRESS | HOLD: MODE is FS7, its hold opens the next footswitch mode. PRESS: MODE as stock (FS7's box stays empty). |
| TAP in Stomp | **On** / Off | On: in Stomp mode FS8 toggles its blocks and taps the tempo. Off: it only toggles them (no tap, no beat on its LED). In Preset mode, tap tempo stays available, as stock. |
| Corners Size | **Large** / Medium / Small | The folded corners: 20, 17 or 14 px. |
| Cycle Dots | **Large** / Small | Play View's snapshot cycle: the waiting snapshots as rings as big as the current one, or smaller (more room for the name). |
| DSP Total | **On** / Off | The DSP total at the top right of the Edit view. |
| DSP Edit Blocks | **On** / Off | Each block's DSP share in the Edit view. |
| DSP Model Browser | **On** / Off | Each model's DSP cost in the model browser. |

Settings are kept through power-off, as the stock ones, and since 2.1 HX Edit no longer puts them back to their
defaults when it imports a preset or writes the Global Settings. Resetting the Global Settings on the unit still does.

## Known limitations

- **HX Stomp XL, firmware 3.80.0 only.** The build refuses any other file.
- **No external footswitches**: the EXP/FS jack's two footswitches (FS7, FS8) are the ones MODE and TAP now are. An
  expression pedal works as before.
- **HX Edit knows four snapshots**: its preset exports and backups keep snapshots 1–4 only. The unit itself keeps 5–8.
  Command Center commands calling snapshots 5–8 are set on the unit, not in HX Edit. Their names and colours can be
  edited in HX Edit once one of them is selected on the unit (HX Edit numbers them 1–4, but the changes apply to 5–8).
  **To copy a preset, save it to another place on the unit itself** (SAVE): a copy made with HX Edit (export, import,
  or dragging it to another place) loses snapshots 5–8 and the Command Center calls to them.
- **Restoring the Global Settings from an HX Edit backup** leaves the Stomp DXL settings as they are: set them again on
  the unit if needed.
- **Presets and the official firmware.** Presets saved with Stomp DXL load and play on the official firmware, which
  knows four snapshots only. **Before going back to it, remove every Command Center call to snapshots 5–8** (on
  FS1–FS6): the official firmware reads past its four snapshots to draw such a switch, and its main screen can freeze
  (seen with calls to snapshots 7 and 8; calls to 5 and 6 showed as empty switches in our tests, but nothing
  guarantees it). If it freezes, start from another preset, open that one and stay in the Edit view to remove the
  calls. Then expect these differences:
  - a preset saved while a snapshot 5–8 was playing comes up with snapshots 5–8 in the places of 1–4 (Stomp DXL
    stores the bank playing as the preset's main snapshots, so that it reopens on that snapshot at once, with its sound);
  - snapshots of the other bank are not shown, and are lost if the preset is saved there;
  - **snapshot cycles** (one switch calling several snapshots) only keep the values of snapshots 1–4: set the Command
    Center up again for any cycle that went through snapshots 5–8, or for a preset saved on one of them;
  - MODE and TAP are back to their stock roles; blocks assigned to them stay assigned to FS7/FS8 (the jack's
    external footswitches);
  - a NAM block opens as the stock Xenomorph Fuzz Mono (NAM takes its place), with NAM's settings read as the fuzz's.

  Keep your HX Edit backup (taken before installing) if you may go back to the official firmware.
- **Presets made on the official firmware** with several snapshots assigned to one footswitch can show inconsistent
  assignments or display once Stomp DXL is installed. Set those footswitches up again.
- **The boxes are narrower** than the stock ones (four columns instead of three): about seven or eight characters per line
  fit; give your snapshots and blocks short names.
- **One effect per virtual footswitch** is the intended use: with several, the bar and the hold's confirmation take
  the first one's colour. To switch several effects at once, use snapshots.
- **A two-line name hides the bar's type.** In the classic Stomp view, when the box's own block has a name on two
  lines, the bar under it is thinner and does not show the type (DST, DLY…) of the block the virtual footswitch controls.
  Its colour still tells the block's family, but when both blocks share a family (two distortions, say), a thin bar
  in that colour can read as a parameter rather than a second effect. Workaround: give the box's block a shorter name
  in HX Edit, one that fits on one line.
- **Preset and Snapshot footswitch modes** have not been tested in depth: Stomp DXL is made for Stomp mode, and bugs may
  remain in the other modes.
- A footswitch that has a long press acts on its **release** (the hold has to be told from a click), and so does the
  hold itself (it can be cancelled until then).
- **The camera does not follow a hold.** In Play View, while you hold a switch cycling snapshots, the band fills with
  the colour of the snapshot to come, but the camera at its right keeps the colour and number of the snapshot playing
  until the change is made.
- **Several holds at once**: only one ON / OFF (or MAX / MIN) blinks at a time, in the bar of the first hold made.
- **Rare freeze: long press + preset change.** Changing preset while a footswitch is held down (long press under way)
  can, now and then, freeze the unit; switch it off and on again. Not a playing situation, but avoid it, live
  especially. To be fixed in a later version.
- **Known display glitches**, harmless (the sound is not affected):
  - when a preset with a long name loads, the end of its name can be hidden for a split second before it shows whole;
  - preset and snapshot changes can still, rarely, show a very brief flicker of the screen;
  - now and then (a tap tempo), a small black area can show at the left edge of a box in the bottom row (FS4, FS5 or
    FS6), until the next change on the screen.
- A footswitch with a Command Center **Preset** command shows the preset's number and its name on two lines; a long name
  is cut to fit the narrow box.

Tip: a footswitch that needs two presses to change snapshot usually has **leftover assignments**: a Command Center
command whose value differs from one snapshot to another, or blocks assigned to the same switch (hidden behind the
snapshot box). Clear the switch's Command Center commands and assign them again. A **folded corner at the top right**
that you did not expect points to such a command.

## Get it

Open the **[build page](https://fredbend.github.io/stomp-dxl/)**, choose your copy of the official
**HX_Stomp_XL_v3.80.0_0x103966115.hxf** (the file Line 6 Updater installs, available from Line 6) and click
**Build Stomp DXL**. It takes a minute or two, right in your browser: nothing to install, and your file is not uploaded
anywhere. The page checks the result before offering it for download.

The same page converts your NAM captures for NAM A2 Lite, shows how to load them, and how to recover.

## Install
1. **Back up** with HX Edit (File > Create Backup).
2. Open **Line 6 Updater**, choose your HX Stomp XL, then **Choose File** and select the built `.hxf`.
3. After the restart, check a preset or two. Presets saved with Stomp DXL load on the official firmware too.

To go back to the official firmware, install the official `.hxf` the same way.

## Recovery

If the unit does not start normally: switch it off, **hold Page Right (>) while switching it on**. The screen stays
dark and Line 6 Updater shows an *NXP - DFU* device: choose **HX Stomp XL**, then the **official** `.hxf`. This mode lives
in the unit's boot loader, which this project never touches.

## Feedback

Found a bug, a display glitch, or have an idea to make it better on stage? Please open an
[issue](../../issues) on this repository: what you did, what you expected, what happened (a phone photo of the screen
helps a lot), and your firmware build. Suggestions are welcome too.

This is a one-person project, made in my spare time: I will do my best to answer, but my time and resources are
limited, so replies may take a while, and not every request can be taken on. Thank you for your patience.

## Development

**For developers only.** You do not need any of this to use Stomp DXL: the [build page](https://fredbend.github.io/stomp-dxl/)
does it all. This is for those who want to change the code, or to check that the page gives the same file as the
published sources.

<details>
<summary><b>Building from source, on your computer</b></summary>

You need:
- your copy of the official **HX_Stomp_XL_v3.80.0_0x103966115.hxf** (MD5 `329e3a26d60d3de1988b6785fa833ee1`);
- **Python 3.12** and `pip install -r requirements.txt`;
- **LLVM clang** ([releases](https://github.com/llvm/llvm-project/releases); on Windows the installer's default
  `C:\Program Files\LLVM\bin\clang.exe` is found, elsewhere set `HX_CLANG` to clang's path if needed);
- the two projects it builds on, cloned into `third_party/` (see [third_party/README.md](third_party/README.md)).

Then:

```sh
python build.py path/to/HX_Stomp_XL_v3.80.0_0x103966115.hxf
```

The firmware is written to `build/HX_Stomp_XL_v3.80.0_Stomp-DXL_v2.1.hxf` (`-o` to choose another name). The build is
reproducible: the same inputs give the same file, byte for byte (MD5 `dc805d644478c211137ef82c7db400a4` for v2.1),
from the build page as from `build.py`, which the page itself runs in the browser.

</details>

More in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md): the layout of `src/`, the build page and its cache, running a build
from the unit's RAM without installing it, the tests, and the address maps in `research/`.

## How this was made

I have no background in programming or in interface design. The code of this project was written with
[Claude Code](https://www.anthropic.com/claude-code), Anthropic's AI coding assistant.

What the firmware is, though, comes from the direction I gave it and from testing it, again and again, on my own
HX Stomp XL: what each switch should do on stage, what the screen should show and how it should read, which settings
are worth having, and above all spotting what was wrong, down to a pixel or a split second, until it was right. That
took over three hundred test builds and about fifty hours of my own time.

## Support

Stomp DXL is and will stay free, with every feature for everyone. If it helps you on stage and you would like to
thank me for the time it took, you can leave a tip on [Ko-fi](https://ko-fi.com/fredbend). This project stands on
[HXtra](https://github.com/wisemandenny/hxtra) and [hx-stomp-nam-lite](https://github.com/nocaseguy/hx-stomp-nam-lite):
please consider supporting their author too.

## Credits and licence

Stomp DXL is free software under the **GNU GPL v3 or later** ([LICENSE](LICENSE)). It is built on
[HXtra](https://github.com/wisemandenny/hxtra) and [hx-stomp-nam-lite](https://github.com/nocaseguy/hx-stomp-nam-lite),
both GPL-3.0: thank you to their authors, whose tools and research made this possible. It is not affiliated with them:
report its bugs here. Details in [NOTICE](NOTICE).

The [build page](https://fredbend.github.io/stomp-dxl/) follows their own build pages
([HXtra's](https://wisemandenny.github.io/hxtra/web/), [hx-stomp-nam-lite's](https://nocaseguy.github.io/hx-stomp-nam-lite/web/)):
the idea of building in the browser with the projects' own Python tools run by Pyodide, the M4 code prepared in advance
since a browser has no assembler, and the page's steps (convert your captures, load and play them, recovery, questions).
The capture converter is hx-stomp-nam-lite's own, and the capture and recovery instructions are adapted from both pages.

Line 6, HX Stomp, HX Stomp XL and HX Edit are trademarks of Yamaha Guitar Group, Inc. This project is not affiliated with,
endorsed by or supported by Line 6 or Yamaha Guitar Group. **Use at your own risk.**
