package options;

// Guia das funções da versão fan made
class GuideSubState extends MusicBeatSubstate
{
	var pages:Array<Array<String>>;

	var page:Int = 0;
	var title:FlxText;
	var body:FlxText;
	var footer:FlxText;

	public function new()
	{
		super();
		pages = [
		[Language.getPhrase('guide_title_0', 'FREEPLAY'),
			Language.getPhrase('guide_body_0', 'TAB: search by song or mod name. Up/down chooses, ENTER goes, ESC closes.\n\nBar on the right: click and drag. The mouse wheel also works.\n\nCTRL: opens the modifiers (Mania, Opponent, Practice, Replay).')],
		[Language.getPhrase('guide_title_1', '1K TO 9K AND OPPONENT'),
			Language.getPhrase('guide_body_1', 'Freeplay > CTRL > Mania: pick 1 to 9 keys. Outside 4K the chart is rearranged.\n\nKeys: Options > Controls, press ALT to switch between 1K and 9K (outside 4K, keyboard only).\n\nColors: Options > Mania Colors.\n\nCTRL > Play as Opponent: play the opponent notes.')],
		[Language.getPhrase('guide_title_2', 'PRACTICE'),
			Language.getPhrase('guide_body_2', 'Turn on CTRL > Practice Mode.\n\nF6: loop start\nF7: loop end\nF8: clear loop\nF9 / F10: slower / faster\n\nThe screen shows the 10 seconds where you missed the most.')],
		[Language.getPhrase('guide_title_3', 'REPLAYS'),
			Language.getPhrase('guide_body_3', 'Just finish a song on the keyboard, from the beginning, without Practice, Botplay, Mirror or Random: the replay is saved by itself.\n\nTo watch: select the same song in freeplay and press F3.')],
		[Language.getPhrase('guide_title_4', 'MODS'),
			Language.getPhrase('guide_body_4', 'Mods menu: drag a folder or .zip onto the window to install. Press E to export the mod as ZIP (exports folder).\n\nV-Slice and Codename mods: put them in mods and open the mods menu or freeplay. .hxc / .hx scripts are not converted.\n\nThe scripts folder of other global mods does not run during songs.')],
		[Language.getPhrase('guide_title_5', 'PERFORMANCE'),
			Language.getPhrase('guide_body_5', 'Options > Graphics > Sprite Quality: 100%, 75% or 50%. Shrinks character and stage images with XML or static (Animate Atlas stays at 100%). Applies on the next song.\n\nOn the same screen you can turn off Shaders and turn on Low Quality.\n\nF5 in the pause menu: reloads the song.')],
		[Language.getPhrase('guide_title_6', 'LOOKS AND EDITORS'),
			Language.getPhrase('guide_body_6', 'Options > HUD Editor: drag health, score and time bar. RESET restores the default.\n\nOptions > Visuals > Screen Shake: turns off screen shake.\n\nStage Editor: drag objects with the mouse, ALT snaps to a grid, CTRL+Z undoes a drag and CTRL+D duplicates.')]
		];
		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF15122B));
		title = label(50, 44, 0xFFB7A8FF);
		body = label(160, 28, 0xFFFFFFFF);
		footer = label(FlxG.height - 60, 22, 0xFF9D93C9);
		refresh();
	}

	function label(y:Float, size:Int, color:Int):FlxText
	{
		var text:FlxText = new FlxText(100, y, FlxG.width - 200, '', size);
		text.setFormat(Paths.font('vcr.ttf'), size, color, CENTER);
		add(text);
		return text;
	}

	function refresh()
	{
		title.text = pages[page][0];
		body.text = pages[page][1];
		footer.text = Language.getPhrase('guide_footer', 'LEFT / RIGHT: page {1} of {2}     ESC: back', [page + 1, pages.length])
			+ '\nPsych Engine 1.0.5 Fan Made - Kaic Mods 3';
		footer.y = FlxG.height - 70;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(controls.UI_LEFT_P || controls.UI_RIGHT_P)
		{
			page = FlxMath.wrap(page + (controls.UI_RIGHT_P ? 1 : -1), 0, pages.length - 1);
			FlxG.sound.play(Paths.sound('scrollMenu'));
			refresh();
		}
		if(controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			close();
		}
	}
}
