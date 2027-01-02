package options;

// Guia das funções da versão fan made
class GuideSubState extends MusicBeatSubstate
{
	var pages:Array<Array<String>>;

	var page:Int = 0;
	var title:FlxText;
	var body:FlxText;
	var footer:FlxText;
	var counter:FlxText;

	var accentBar:FlxSprite;
	var highlight:FlxSprite;
	var progress:FlxSprite;
	var tabs:Array<FlxText> = [];
	var tabAreas:Array<FlxSprite> = [];
	var mouseWasVisible:Bool;

	// uma cor por página
	static var accents:Array<Int> = [0xFF7C5CFF, 0xFFFF5C9D, 0xFF22D3EE, 0xFFFFB547, 0xFF5CE08A, 0xFF4EA8FF, 0xFFFF6B5C, 0xFFC77DFF, 0xFF3DDC97, 0xFFFFD166, 0xFFF78FB3];

	static inline var SIDE_X:Int = 40;
	static inline var SIDE_W:Int = 320;
	static inline var TAB_Y:Int = 130;
	static inline var TAB_H:Int = 52; // cabem 11 abas em 720 px
	static inline var CARD_X:Int = 390;

	public function new()
	{
		super();
		pages = [
			[Language.getPhrase('guide_title_0', 'FREEPLAY'),
				Language.getPhrase('guide_body_0', 'TAB: opens the search. Type part of the song or mod name, choose with up/down and press ENTER.\nThe bar on the right: drag it with the mouse to move through the list fast.\nF4: jumps to a random song.\nHOME / END: first and last song.\nBottom left: approximate length and BPM of the selected song.')],
			[Language.getPhrase('guide_title_1', 'FAVORITES AND FILTERS'),
				Language.getPhrase('guide_body_1', 'F: marks the selected song as favorite (press again to remove).\n\nFavorites get a heart next to the name.\n\nQ / E: changes the filter (all, A-Z, favorites, recent, best score and each mod). The current filter is shown at the top of the screen.')],
			[Language.getPhrase('guide_title_2', '1K TO 9K'),
				Language.getPhrase('guide_body_2', 'In freeplay press CTRL and change Mania to choose 1 to 9 keys. Outside 4K the chart is rearranged automatically.\n\nKeys: Options > Controls, press ALT to see each mode.\n\nColors: Options > Note Colors, press ALT to go from 4K to the other modes. Left/right picks the note, up/down the color, SHIFT + up/down adjusts the tone.')],
			[Language.getPhrase('guide_title_3', 'CTRL: MODIFIERS AND PRACTICE'),
				Language.getPhrase('guide_body_3', 'Play as Opponent: you play the opponent\'s notes.\nMirror Notes: left becomes right.\nRandom Notes: shuffles the lanes.\n\nPractice Mode: you don\'t die and can use F6 (loop start), F7 (loop end), F8 (clear) and F9/F10 (speed). The screen shows where you missed most.')],
			[Language.getPhrase('guide_title_4', 'REPLAYS'),
				Language.getPhrase('guide_body_4', 'Finish a song on the keyboard from the beginning (no Practice, Botplay, Mirror or Random) and the replay is saved.\n\nTo watch: select the same song and press F3.')],
			[Language.getPhrase('guide_title_5', 'MODS'),
				Language.getPhrase('guide_body_5', 'Install: open the mods menu and drag a folder or .zip onto the window.\nE: exports the selected mod to the exports folder.\nTAB: search a mod by name or folder, choose with up/down and press ENTER.\nThe description shows the mod type (Psych, V-Slice or Codename).\n\nV-Slice and Codename mods: songs, characters and stages are converted when you open the menus. Their .hxc/.hx scripts are not converted.\n\nGlobal mods don\'t run their scripts folder during other mods\' songs.')],
			[Language.getPhrase('guide_title_8', 'MENUS'),
				Language.getPhrase('guide_body_8', 'Main menu: put the mouse over an icon and its name jumps in, letter by letter.\n\nOptions: a short description of the selected option is shown on screen.')],
			[Language.getPhrase('guide_title_6', 'PERFORMANCE'),
				Language.getPhrase('guide_body_6', 'Options > Graphics:\nSprite Quality: smaller character and stage images use less memory (look blurrier).\nFramerate: up to 1000. It is a limit, your PC reaches what it can.\nShaders off and Low Quality on help weak PCs.\n\nF5 in the pause menu reloads the song.')],
			[Language.getPhrase('guide_title_7', 'HUD AND SCREEN'),
				Language.getPhrase('guide_body_7', 'Options > HUD Editor: drag the notes, health bar, score and time bar.\n\nOptions > Visuals: judgement counter, early/late indicator and screen shake.')],
			[Language.getPhrase('guide_title_9', 'STAGE EDITOR: CONTROLS'),
				Language.getPhrase('guide_body_9', 'Mouse: drag to move, wheel to zoom, middle button to move the view.\nArrows: move. ALT: grid. SHIFT: faster. CTRL: precise.\nCTRL+Z / CTRL+Y: undo / redo. CTRL+S: save.\nCTRL+C / V: copy / paste position. CTRL+D: duplicate.\nComma / period: rotate. N / M: scale. [ ]: opacity. X / Y: flip.\nPageUp / PageDown: layer. B: lock. V: hide.\nG: 50 px grid. F: focus object. F1: help.')],
			[Language.getPhrase('guide_title_10', 'STAGE EDITOR: TOOLS'),
				Language.getPhrase('guide_body_10', 'T: toolbox.\nObjeto: center, cover screen, reset, mirror copy, repeat, parallax.\nGrupo: SHIFT+click marks objects to move and align together.\nVista: character cameras, screen frame, night filter, camera tour, dancing.\nArquivo: save, copy JSON, backups.\n\nCameras: drag the red squares (BF, DAD, GF). H hides them, 1 / 2 / 3 jump to each one. Change their opacity in the Camera tab. They only appear in the editor.')]
		];

		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF0F0C1F));
		add(new FlxSprite().makeGraphic(FlxG.width, 96, 0xFF191432));
		accentBar = new FlxSprite(0, 96).makeGraphic(FlxG.width, 4, FlxColor.WHITE);
		add(accentBar);
		label(SIDE_X, 22, 700, 40, FlxColor.WHITE, 'GUIA FAN MADE');
		label(SIDE_X, 66, 700, 16, 0xFF9D93C9, 'Psych Engine 1.0.5 - Kaic Mods 3');
		counter = label(FlxG.width - 240, 34, 200, 32, FlxColor.WHITE, '');
		counter.alignment = RIGHT;

		highlight = card(SIDE_X, TAB_Y, SIDE_W, TAB_H - 8, FlxColor.WHITE);
		for (i in 0...pages.length)
		{
			var area:FlxSprite = new FlxSprite(SIDE_X, TAB_Y + i * TAB_H).makeGraphic(SIDE_W, TAB_H - 8, FlxColor.TRANSPARENT, true);
			// só serve para o clique: invisível, e com imagem própria (senão copia o destaque)
			area.visible = false;
			tabAreas.push(area);
			var tab:FlxText = label(SIDE_X + 18, area.y, SIDE_W - 30, 17, FlxColor.WHITE, pages[i][0]);
			tab.y = area.y + (area.height - tab.height) / 2;
			tabs.push(tab);
		}

		card(CARD_X, TAB_Y, FlxG.width - CARD_X - 40, FlxG.height - TAB_Y - 90, 0xFF1D1838);
		title = label(CARD_X + 32, TAB_Y + 24, FlxG.width - CARD_X - 100, 34, FlxColor.WHITE, '');
		body = label(CARD_X + 32, TAB_Y + 90, FlxG.width - CARD_X - 100, 22, 0xFFE8E5F7, '');

		add(new FlxSprite(CARD_X, FlxG.height - 70).makeGraphic(FlxG.width - CARD_X - 40, 6, 0xFF2C2552));
		progress = new FlxSprite(CARD_X, FlxG.height - 70).makeGraphic(1, 6, FlxColor.WHITE);
		progress.origin.set(0, 0);
		add(progress);
		footer = label(CARD_X, FlxG.height - 48, FlxG.width - CARD_X - 40, 17, 0xFF9D93C9, '');

		mouseWasVisible = FlxG.mouse.visible;
		FlxG.mouse.visible = true;
		refresh();
	}

	function label(x:Float, y:Float, width:Float, size:Int, color:Int, value:String):FlxText
	{
		var text:FlxText = new FlxText(x, y, width, value, size);
		text.setFormat(Paths.font('vcr.ttf'), size, color, LEFT);
		add(text);
		return text;
	}

	// retângulo de cantos arredondados
	function card(x:Float, y:Float, width:Int, height:Int, color:Int):FlxSprite
	{
		var sprite:FlxSprite = new FlxSprite(x, y).makeGraphic(width, height, FlxColor.TRANSPARENT, true);
		flixel.util.FlxSpriteUtil.drawRoundRect(sprite, 0, 0, width, height, 22, 22, color);
		add(sprite);
		return sprite;
	}

	function refresh()
	{
		var accent:Int = accents[page % accents.length];
		accentBar.color = accent;
		highlight.color = accent;
		progress.color = accent;
		counter.color = accent;
		title.color = accent;

		title.text = pages[page][0];
		body.text = StringTools.replace(pages[page][1], '—', '-'); // a fonte vcr não tem travessão
		counter.text = '${page + 1}/${pages.length}';

		#if DISCORD_ALLOWED
		DiscordClient.changePresence('Lendo o Guia Fan Made', 'Página ${page + 1}/${pages.length}: ${pages[page][0]}');
		#end

		// textos longos (ou traduções) diminuem até caber no cartão
		var size:Int = 22;
		body.size = size;
		while(body.height > FlxG.height - TAB_Y - 190 && size > 13)
			body.size = --size;

		for (i in 0...tabs.length)
			tabs[i].alpha = i == page ? 1 : 0.55;

		footer.text = Language.getPhrase('guide_footer', 'LEFT / RIGHT: page {1} of {2}     ESC: back', [page + 1, pages.length]);
		progress.scale.x = (FlxG.width - CARD_X - 40) * (page + 1) / pages.length;

		FlxTween.cancelTweensOf(highlight);
		FlxTween.cancelTweensOf(title);
		FlxTween.cancelTweensOf(body);
		FlxTween.tween(highlight, {y: TAB_Y + page * TAB_H}, 0.2, {ease: FlxEase.quadOut});
		title.x = body.x = CARD_X + 62;
		title.alpha = body.alpha = 0;
		FlxTween.tween(title, {x: CARD_X + 32, alpha: 1}, 0.25, {ease: FlxEase.quadOut});
		FlxTween.tween(body, {x: CARD_X + 32, alpha: 1}, 0.3, {ease: FlxEase.quadOut});
	}

	function select(next:Int)
	{
		if(next == page) return;
		page = next;
		FlxG.sound.play(Paths.sound('scrollMenu'));
		refresh();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		var step:Int = 0;
		if(controls.UI_LEFT_P || controls.UI_UP_P) step = -1;
		else if(controls.UI_RIGHT_P || controls.UI_DOWN_P) step = 1;
		else if(FlxG.mouse.wheel != 0) step = FlxG.mouse.wheel > 0 ? -1 : 1;
		if(step != 0) select(FlxMath.wrap(page + step, 0, pages.length - 1));

		if(FlxG.mouse.justPressed)
			for (i in 0...tabAreas.length)
				if(FlxG.mouse.overlaps(tabAreas[i])) select(i);

		if(controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			FlxG.mouse.visible = mouseWasVisible;
			// volta o aviso do menu de onde o guia foi aberto
			#if DISCORD_ALLOWED
			DiscordClient.changePresence(Std.isOfType(FlxG.state, OptionsState) ? 'Nas configurações' : 'No menu principal');
			#end
			close();
		}
	}
}
