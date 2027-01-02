package states;

import objects.AttachedSprite;

class CreditsState extends MusicBeatState
{
	var curSelected:Int = -1;

	private var grpOptions:FlxTypedGroup<Alphabet>;
	private var iconArray:Array<AttachedSprite> = [];
	private var creditsStuff:Array<Array<String>> = [];

	var bg:FlxSprite;
	var descText:FlxText;
	var intendedColor:FlxColor;
	var descBox:AttachedSprite;

	var offsetThing:Float = -75;
	var txtCounter:FlxText;

	// páginas: '' = créditos da engine, o resto = um mod cada
	static var curPage:Int = 0;
	static var enterDir:Int = -1; // lado de onde os nomes entram
	var pages:Array<String> = [''];
	var exitDir:Int = -1;
	var btnPrev:FlxSprite;
	var btnNext:FlxSprite;

	// Mods de cada criador. A chave é o nome igual ao da lista de créditos.
	// Exemplo: "Kaic Mods 3" => ["Nome do mod 1", "Nome do mod 2"],
	var creatorMods:Map<String, Array<String>> = [
		"Kaic Mods 3" => ["Retro Arcade", "Miku", "Elements", "Badman"],
		"Kaicmods" => ["Retro Arcade", "Miku", "Elements", "Badman"]
	];

	override function create()
	{
		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("Vendo os créditos", null);
		#end

		persistentUpdate = true;
		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		add(bg);
		bg.screenCenter();
		
		// quadriculado em movimento, igual ao menu inicial
		var grid = new flixel.addons.display.FlxBackdrop(flixel.addons.display.FlxGridOverlay.createGrid(80, 80, 160, 160, true, 0x26FFFFFF, 0x0));
		grid.velocity.set(30, 30);
		add(grid);

		grpOptions = new FlxTypedGroup<Alphabet>();
		add(grpOptions);

		var defaultList:Array<Array<String>> = [ //Name - Icon name - Description - Link - BG Color
			["Psych Engine 1.0.5 Fan Made"],
			["Kaic Mods 3",			"kaicmods",			"Criador desta versao fan made",								"",	"7C5CFF"],
			[""],
			["Psych Engine Team"],
			["Shadow Mario",		"shadowmario",		"Main Programmer and Head of Psych Engine",					"https://ko-fi.com/shadowmario",	"444444"],
			["Riveren",				"riveren",			"Main Artist/Animator of Psych Engine",						"https://x.com/riverennn",			"14967B"],
			[""],
			["Former Engine Members"],
			["bb-panzu",			"bb",				"Ex-Programmer of Psych Engine",							"https://x.com/bbsub3",				"3E813A"],
			[""],
			["Engine Contributors"],
			["crowplexus",			"crowplexus",	"Linux Support, HScript Iris, Input System v3, and Other PRs",	"https://twitter.com/IamMorwen",	"CFCFCF"],
			["Kamizeta",			"kamizeta",			"Creator of Pessy, Psych Engine's mascot.",				"https://www.instagram.com/cewweey/",	"D21C11"],
			["MaxNeton",			"maxneton",			"Loading Screen Easter Egg Artist/Animator.",	"https://bsky.app/profile/maxneton.bsky.social","3C2E4E"],
			["Keoiki",				"keoiki",			"Note Splash Animations and Latin Alphabet",				"https://x.com/Keoiki_",			"D2D2D2"],
			["SqirraRNG",			"sqirra",			"Crash Handler and Base code for\nChart Editor's Waveform",	"https://x.com/gedehari",			"E1843A"],
			["EliteMasterEric",		"mastereric",		"Runtime Shaders support and Other PRs",					"https://x.com/EliteMasterEric",	"FFBD40"],
			["MAJigsaw77",			"majigsaw",			".MP4 Video Loader Library (hxvlc)",						"https://x.com/MAJigsaw77",			"5F5F5F"],
			["iFlicky",				"flicky",			"Composer of Psync and Tea Time\nAnd some sound effects",	"https://x.com/flicky_i",			"9E29CF"],
			["KadeDev",				"kade",				"Fixed some issues on Chart Editor and Other PRs",			"https://x.com/kade0912",			"64A250"],
			["superpowers04",		"superpowers04",	"LUA JIT Fork",												"https://x.com/superpowers04",		"B957ED"],
			["CheemsAndFriends",	"cheems",			"Creator of FlxAnimate",									"https://x.com/CheemsnFriendos",	"E1E1E1"],
			[""],
			["Funkin' Crew"],
			["ninjamuffin99",		"ninjamuffin99",	"Programmer of Friday Night Funkin'",						"https://x.com/ninja_muffin99",		"CF2D2D"],
			["PhantomArcade",		"phantomarcade",	"Animator of Friday Night Funkin'",							"https://x.com/PhantomArcade3K",	"FADC45"],
			["evilsk8r",			"evilsk8r",			"Artist of Friday Night Funkin'",							"https://x.com/evilsk8r",			"5ABD4B"],
			["kawaisprite",			"kawaisprite",		"Composer of Friday Night Funkin'",							"https://x.com/kawaisprite",		"378FC7"],
			[""],
			["Psych Engine Discord"],
			["Join the Psych Ward!", "discord", "", "https://discord.gg/2ka77eMXDv", "5165F6"]
		];
		
		#if MODS_ALLOWED
		for (mod in Mods.parseList().enabled)
			if(getModCredits(mod).length > 0) pages.push(mod);
		#end
		curPage = FlxMath.wrap(curPage, 0, pages.length - 1);

		// só mostra os créditos da página atual
		creditsStuff = defaultList;
		#if MODS_ALLOWED
		if(pages[curPage] != '') creditsStuff = getModCredits(pages[curPage]);
		#end
	
		for (i => credit in creditsStuff)
		{
			var isSelectable:Bool = !unselectableCheck(i);
			var optionText:Alphabet = new Alphabet(FlxG.width / 2, 300, credit[0], !isSelectable);
			optionText.isMenuItem = true;
			optionText.targetY = i;
			optionText.changeX = false;
			optionText.snapToPosition();
			grpOptions.add(optionText);

			if(isSelectable)
			{
				if(credit[5] != null)
					Mods.currentModDirectory = credit[5];

				var str:String = 'credits/missing_icon';
				if(credit[1] != null && credit[1].length > 0)
				{
					var fileName = 'credits/' + credit[1];
					if (Paths.fileExists('images/$fileName.png', IMAGE)) str = fileName;
					else if (Paths.fileExists('images/$fileName-pixel.png', IMAGE)) str = fileName + '-pixel';
				}

				var icon:AttachedSprite = new AttachedSprite(str);
				if(str.endsWith('-pixel')) icon.antialiasing = false;
				icon.xAdd = optionText.width + 10;
				icon.sprTracker = optionText;
	
				// using a FlxGroup is too much fuss!
				iconArray.push(icon);
				add(icon);
				Mods.currentModDirectory = '';

				if(curSelected == -1) curSelected = i;
			}
			else optionText.alignment = CENTERED;
		}
		
		var topBar:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 56, FlxColor.BLACK);
		topBar.alpha = 0.7;
		add(topBar);
		add(new FlxSprite(0, 56).makeGraphic(FlxG.width, 4, 0xFFFFD500));

		var title:FlxText = new FlxText(20, 12, 0, "CREDITOS", 32);
		title.setFormat(Paths.font("vcr.ttf"), 32, 0xFFFFD500, LEFT);
		add(title);
		txtCounter = new FlxText(0, 18, FlxG.width - 20, "", 20);
		txtCounter.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, RIGHT);
		add(txtCounter);

		// topo: nome do mod e quem fez
		var modName:String = 'Psych Engine';
		var author:String = 'Psych Engine Team';
		#if MODS_ALLOWED
		var folder:String = pages[curPage];
		if(folder != '')
		{
			var pack:Dynamic = Mods.getPack(folder);
			modName = (pack != null && pack.name != null) ? pack.name : folder;
			author = '';
			for (line in creditsStuff)
			{
				if(line.length < 5) continue;
				if(author == '') author = line[0]; // sem "creator", usa a primeira pessoa
				if(line[2].toLowerCase().indexOf('creator mod') != -1 || line[2].toLowerCase().indexOf('mod creator') != -1)
				{
					author = line[0];
					break;
				}
			}
		}
		#end
		var nameBox:FlxSprite = new FlxSprite(240, 0).makeGraphic(FlxG.width - 480, 92, 0xE6000000);
		add(nameBox);
		var txtMod:FlxText = new FlxText(250, 8, FlxG.width - 500, modName, 36);
		txtMod.setFormat(Paths.font("vcr.ttf"), 36, 0xFFFFD500, CENTER);
		txtMod.wordWrap = false;
		add(txtMod);
		var txtAuthor:FlxText = new FlxText(250, 56, FlxG.width - 500, 'Feito por: ' + author, 22);
		txtAuthor.setFormat(Paths.font("vcr.ttf"), 22, FlxColor.WHITE, CENTER);
		add(txtAuthor);

		// painel lateral: onde clicar/tocar para trocar de mod
		if(pages.length > 1)
		{
			var side:FlxSprite = new FlxSprite(FlxG.width - 230, 190).makeGraphic(220, 220, 0xCC000000);
			add(side);
			var help:FlxText = new FlxText(side.x + 10, side.y + 12, 200, 'Toque nas setas\nou aperte Q / E\npara trocar de mod', 20);
			help.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER);
			add(help);

			btnPrev = new FlxSprite(side.x + 15, side.y + 112).makeGraphic(90, 90, 0xFFFFD500);
			btnNext = new FlxSprite(side.x + 115, side.y + 112).makeGraphic(90, 90, 0xFFFFD500);
			add(btnPrev);
			add(btnNext);
			for (num => button in [btnPrev, btnNext])
			{
				var arrow:FlxText = new FlxText(button.x, button.y + 20, 90, num == 0 ? '<' : '>', 48);
				arrow.setFormat(Paths.font("vcr.ttf"), 48, FlxColor.BLACK, CENTER);
				add(arrow);
			}
			FlxG.mouse.visible = true;
		}

		descBox = new AttachedSprite();
		descBox.makeGraphic(1, 1, FlxColor.BLACK);
		descBox.xAdd = -10;
		descBox.yAdd = -10;
		descBox.alphaMult = 0.6;
		descBox.alpha = 0.6;
		add(descBox);

		descText = new FlxText(50, FlxG.height + offsetThing - 25, 1180, "", 32);
		descText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER/*, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK*/);
		descText.scrollFactor.set();
		//descText.borderSize = 2.4;
		descBox.sprTracker = descText;
		add(descText);

		bg.color = CoolUtil.colorFromString(creditsStuff[curSelected][4]);
		intendedColor = bg.color;
		changeSelection();

		// entrada: nomes chegam pela esquerda, um depois do outro
		for (num => item in grpOptions.members)
		{
			var delay:Float = Math.min(Math.abs(num - curSelected), 6) * 0.05;
			if(item.bold)
			{
				var home:Float = item.x;
				item.x += enterDir * FlxG.width;
				FlxTween.tween(item, {x: home}, 0.5, {ease: FlxEase.backOut, startDelay: delay});
			}
			else item.x = enterDir < 0 ? -500 - delay * 2000 : FlxG.width + 200 + delay * 2000;
		}
		super.create();
	}

	var quitting:Bool = false;
	var holdTime:Float = 0;
	override function update(elapsed:Float)
	{
		if (FlxG.sound.music.volume < 0.7)
		{
			FlxG.sound.music.volume += 0.5 * elapsed;
		}

		if(!quitting)
		{
			if(creditsStuff.length > 1)
			{
				var shiftMult:Int = 1;
				if(FlxG.keys.pressed.SHIFT) shiftMult = 3;

				var upP = controls.UI_UP_P;
				var downP = controls.UI_DOWN_P;

				if (upP)
				{
					changeSelection(-shiftMult);
					holdTime = 0;
				}
				if (downP)
				{
					changeSelection(shiftMult);
					holdTime = 0;
				}

				if(controls.UI_DOWN || controls.UI_UP)
				{
					var checkLastHold:Int = Math.floor((holdTime - 0.5) * 10);
					holdTime += elapsed;
					var checkNewHold:Int = Math.floor((holdTime - 0.5) * 10);

					if(holdTime > 0.5 && checkNewHold - checkLastHold > 0)
					{
						changeSelection((checkNewHold - checkLastHold) * (controls.UI_UP ? -shiftMult : shiftMult));
					}
				}
			}

			if(controls.ACCEPT && (creditsStuff[curSelected][3] == null || creditsStuff[curSelected][3].length > 4)) {
				CoolUtil.browserLoad(creditsStuff[curSelected][3]);
			}
			var tapPrev:Bool = btnPrev != null && FlxG.mouse.justPressed && FlxG.mouse.overlaps(btnPrev);
			var tapNext:Bool = btnNext != null && FlxG.mouse.justPressed && FlxG.mouse.overlaps(btnNext);
			if(!quitting && pages.length > 1 && (FlxG.keys.justPressed.Q || FlxG.keys.justPressed.E || tapPrev || tapNext))
			{
				var change:Int = (FlxG.keys.justPressed.E || tapNext) ? 1 : -1;
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
				leave(-change, function()
				{
					curPage = FlxMath.wrap(curPage + change, 0, pages.length - 1);
					enterDir = change;
					FlxTransitionableState.skipNextTransIn = true;
					FlxTransitionableState.skipNextTransOut = true;
					MusicBeatState.resetState();
				});
			}
			if (!quitting && controls.BACK)
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				enterDir = -1;
				leave(-1, function() MusicBeatState.switchState(new MainMenuState()));
			}
		}
		
		for (item in grpOptions.members)
		{
			if(!item.bold)
			{
				var lerpVal:Float = Math.exp(-elapsed * 12);
				if(quitting)
				{
					item.x = FlxMath.lerp(exitDir < 0 ? -1500 : FlxG.width + 700, item.x, Math.exp(-elapsed * 7));
				}
				else if(item.targetY == 0)
				{
					var lastX:Float = item.x;
					item.screenCenter(X);
					item.x = FlxMath.lerp(item.x - 70, lastX, lerpVal);
				}
				else
				{
					item.x = FlxMath.lerp(200 + -40 * Math.abs(item.targetY), item.x, lerpVal);
				}
			}
		}
		super.update(elapsed);
	}

	// animação de saída; dir: -1 esquerda, 1 direita
	function leave(dir:Int, onDone:Void->Void)
	{
		quitting = true;
		exitDir = dir;
		for (item in grpOptions.members)
		{
			FlxTween.cancelTweensOf(item);
			if(item.bold) FlxTween.tween(item, {x: item.x + dir * FlxG.width}, 0.4, {ease: FlxEase.backIn});
		}
		if(moveTween != null) moveTween.cancel();
		FlxTween.tween(descText, {y: FlxG.height + 40}, 0.35, {ease: FlxEase.quadIn});
		new FlxTimer().start(0.45, function(_) onDone());
	}

	var moveTween:FlxTween = null;
	function changeSelection(change:Int = 0)
	{
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		do
		{
			curSelected = FlxMath.wrap(curSelected + change, 0, creditsStuff.length - 1);
		}
		while(unselectableCheck(curSelected));

		var newColor:FlxColor = CoolUtil.colorFromString(creditsStuff[curSelected][4]);
		//trace('The BG color is: $newColor');
		if(newColor != intendedColor)
		{
			intendedColor = newColor;
			FlxTween.cancelTweensOf(bg);
			FlxTween.color(bg, 1, bg.color, intendedColor);
		}

		for (num => item in grpOptions.members)
		{
			item.targetY = num - curSelected;
			if(!unselectableCheck(num)) {
				item.alpha = 0.6;
				if (item.targetY == 0) {
					item.alpha = 1;
				}
			}
		}

		var desc:String = creditsStuff[curSelected][2];
		var mods:Array<String> = creatorMods.get(creditsStuff[curSelected][0]);
		if(mods != null)
			desc += '\n\nMods: ' + (mods.length > 0 ? mods.join(', ') : 'lista em breve');
		descText.text = desc;

		var total:Int = 0;
		var position:Int = 0;
		for (i in 0...creditsStuff.length)
		{
			if(unselectableCheck(i)) continue;
			total++;
			if(i <= curSelected) position++;
		}
		txtCounter.text = position + ' / ' + total;
		if(descText.text.trim().length > 0)
		{
			descText.visible = descBox.visible = true;
			descText.y = FlxG.height - descText.height + offsetThing - 60;
	
			if(moveTween != null) moveTween.cancel();
			moveTween = FlxTween.tween(descText, {y : descText.y + 75}, 0.25, {ease: FlxEase.sineOut});
	
			descBox.setGraphicSize(Std.int(descText.width + 20), Std.int(descText.height + 25));
			descBox.updateHitbox();
		}
		else descText.visible = descBox.visible = false;
	}

	#if MODS_ALLOWED
	function getModCredits(folder:String):Array<Array<String>>
	{
		var list:Array<Array<String>> = [];
		var creditsFile:String = Paths.mods(folder + '/data/credits.txt');
		
		#if TRANSLATIONS_ALLOWED
		//trace('/data/credits-${ClientPrefs.data.language}.txt');
		var translatedCredits:String = Paths.mods(folder + '/data/credits-${ClientPrefs.data.language}.txt');
		#end

		if (#if TRANSLATIONS_ALLOWED (FileSystem.exists(translatedCredits) && (creditsFile = translatedCredits) == translatedCredits) || #end FileSystem.exists(creditsFile))
		{
			var firstarray:Array<String> = File.getContent(creditsFile).split('\n');
			var hasPerson:Bool = false;
			for(i in firstarray)
			{
				var arr:Array<String> = i.trim().replace('\\n', '\n').split("::");
				if(arr.length >= 5)
				{
					arr.push(folder);
					hasPerson = true;
				}
				if(arr.length == 1 || arr.length >= 5) list.push(arr);
			}
			if(!hasPerson) list = [];
		}
		return list;
	}
	#end

	private function unselectableCheck(num:Int):Bool {
		return creditsStuff[num].length <= 1;
	}
}
