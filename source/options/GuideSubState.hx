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
				Language.getPhrase('guide_body_0', 'TAB: opens the search. Type part of the song or mod name, choose with up/down and press ENTER.\nThe bar on the right: drag it with the mouse to move through the list fast.\nF4: jumps to a random song.\nHOME / END: first and last song.\nBottom left: approximate length and BPM of the selected song.')],
			[Language.getPhrase('guide_title_1', 'FAVORITES AND FILTERS'),
				Language.getPhrase('guide_body_1', 'F: marks the selected song as favorite (press again to remove).\n\nF1: changes the filter. It goes through ALL, FAVORITES, RECENT (the last 20 you played) and then each mod.')],
			[Language.getPhrase('guide_title_2', '1K TO 9K'),
				Language.getPhrase('guide_body_2', 'In freeplay press CTRL and change Mania to choose 1 to 9 keys. Outside 4K the chart is rearranged automatically.\n\nKeys: Options > Controls, press ALT to see each mode.\n\nColors: Options > Note Colors, press ALT to go from 4K to the other modes. Left/right picks the note, up/down the color, SHIFT + up/down adjusts the tone.')],
			[Language.getPhrase('guide_title_3', 'CTRL: MODIFIERS AND PRACTICE'),
				Language.getPhrase('guide_body_3', 'Play as Opponent: you play the opponent\'s notes.\nMirror Notes: left becomes right.\nRandom Notes: shuffles the lanes.\n\nPractice Mode: you don\'t die and can use F6 (loop start), F7 (loop end), F8 (clear) and F9/F10 (speed). The screen shows where you missed most.')],
			[Language.getPhrase('guide_title_4', 'REPLAYS'),
				Language.getPhrase('guide_body_4', 'Finish a song on the keyboard from the beginning (no Practice, Botplay, Mirror or Random) and the replay is saved.\n\nTo watch: select the same song and press F3.\n\nMP4: put ffmpeg.exe next to the game, turn on CTRL > Export MP4, use fullscreen and press F3. Don\'t pause. Videos go to replays/videos.')],
			[Language.getPhrase('guide_title_5', 'MODS'),
				Language.getPhrase('guide_body_5', 'Install: open the mods menu and drag a folder or .zip onto the window.\nE: exports the selected mod to the exports folder.\n\nV-Slice and Codename mods: songs, characters and stages are converted when you open the menus. Their .hxc/.hx scripts are not converted.\n\nGlobal mods don\'t run their scripts folder during other mods\' songs.')],
			[Language.getPhrase('guide_title_6', 'PERFORMANCE'),
				Language.getPhrase('guide_body_6', 'Options > Graphics:\nSprite Quality: smaller character and stage images use less memory (look blurrier).\nFramerate: up to 1000. It is a limit, your PC reaches what it can.\nShaders off and Low Quality on help weak PCs.\n\nF5 in the pause menu reloads the song.')],
			[Language.getPhrase('guide_title_7', 'HUD, SCREEN AND EDITORS'),
				Language.getPhrase('guide_body_7', 'Options > HUD Editor: drag the notes, health bar, score and time bar.\n\nOptions > Visuals: judgement counter, early/late indicator and screen shake.\n\nStage Editor: drag objects with the mouse, ALT snaps to a grid, CTRL+Z undoes, CTRL+D duplicates.')]
		];
		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF15122B));
		title = label(50, 44, 0xFFB7A8FF);
		body = label(140, 23, 0xFFFFFFFF);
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
