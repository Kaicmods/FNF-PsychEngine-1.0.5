# V-Slice compatibility (~90%)

## Covered
- Charts + metadata + variations (erect etc.)
- Characters: sparrow, multisparrow, animate atlas
- Stages + props → Psych stage JSON
- Weeks/levels grouping
- Audio Inst/Voices (player/opponent)
- Events: FocusCamera, ZoomCamera, PlayAnimation, ScrollSpeed, SetCameraBop, SetHealthIcon, ChangeCharacter, Flash, Fade, PlaySound, SetProperty + generic fallback
- Note kinds: hurt, noanim, alt, gf, hey, non_scoreable + custom noteType scripts
- Runtime scripts: .hxc/.hx via VSliceTranspiler → HScript (Module, NoteKind, Stage, Character)
- Script folders: scripts/, scripts/songs|modules|stages, data/<song>, source/
- Sprite Quality on Animate Atlas (spraycan etc.)

## Not 100%
- Full Polymod merge/@patch
- Complex cutscene timelines (weekend1 dialogue trees)
- Arbitrary .hxc that depends on deep V-Slice class hierarchy
- Official Freeplay/Results/Character Select UI
