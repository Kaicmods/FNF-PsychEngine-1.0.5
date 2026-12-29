package states;

import backend.WeekData;
import backend.Highscore;
import backend.Song;

import flixel.group.FlxGroup;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxRect;

import objects.MenuItem;
import objects.MenuCharacter;

import options.GameplayChangersSubstate;
import substates.ResetScoreSubState;

import backend.StageData;

class StoryMenuState extends MusicBeatState
{
	public static var weekCompleted:Map<String, Bool> = new Map<String, Bool>();

	var scoreText:FlxText;

	private static var lastDifficultyName:String = '';
	var curDifficulty:Int = 1;

	var txtWeekTitle:FlxText;
	var bgSprite:FlxSprite;

	private static var curWeek:Int = 0;

	var txtTracklist:FlxText;

	var grpWeekText:FlxTypedGroup<MenuItem>;
	var grpWeekCharacters:FlxTypedGroup<MenuCharacter>;

	var grpLocks:FlxTypedGroup<FlxSprite>;

	var difficultySelectors:FlxGroup;
	var sprDifficulty:FlxSprite;
	var leftArrow:FlxSprite;
	var rightArrow:FlxSprite;

	var loadedWeeks:Array<WeekData> = [];

	// Animações de entrada, saída e seleção
	static inline var INTRO_TIME:Float = 1.2;
	static inline var EXIT_TIME:Float = 0.65;
	static inline var TEARDOWN_START:Float = 0.85;

	var phase:MenuPhase = INTRO;
	var animTime:Float = 0;

	var bgYellow:FlxSprite;
	var blackBar:FlxSprite;
	var tracksSprite:FlxSprite;
	var curtain:FlxTypedGroup<FlxSprite>;
	var hasBackground:Bool = true;

	// posições "no lugar", para onde/de onde as coisas se movem
	var itemY:Array<Float> = [];
	var charHomeY:Array<Float> = [];
	var tracksHomeX:Float = 0;
	var listHomeX:Float = 0;
	var leftHomeX:Float = 0;
	var diffHomeX:Float = 0;
	var rightHomeX:Float = 0;

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		persistentUpdate = persistentDraw = true;
		PlayState.isStoryMode = true;
		WeekData.reloadWeekFiles(true);

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("In the Menus", null);
		#end

		if(WeekData.weeksList.length < 1)
		{
			FlxTransitionableState.skipNextTransIn = true;
			persistentUpdate = false;
			MusicBeatState.switchState(new states.ErrorState("NO WEEKS ADDED FOR STORY MODE\n\nPress ACCEPT to go to the Week Editor Menu.\nPress BACK to return to Main Menu.",
				function() MusicBeatState.switchState(new states.editors.WeekEditorState()),
				function() MusicBeatState.switchState(new states.MainMenuState())));
			return;
		}

		if(curWeek >= WeekData.weeksList.length) curWeek = 0;

		scoreText = new FlxText(10, 10, 0, Language.getPhrase('week_score', 'WEEK SCORE: {1}', [lerpScore]), 36);
		scoreText.setFormat(Paths.font("vcr.ttf"), 32);

		txtWeekTitle = new FlxText(FlxG.width * 0.7, 10, 0, "", 32);
		txtWeekTitle.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, RIGHT);
		txtWeekTitle.alpha = 0.7;

		var ui_tex = Paths.getSparrowAtlas('campaign_menu_UI_assets');
		bgYellow = new FlxSprite(0, 56).makeGraphic(FlxG.width, 386, 0xFFF9CF51);
		bgSprite = new FlxSprite(0, 56);

		grpWeekText = new FlxTypedGroup<MenuItem>();
		add(grpWeekText);

		blackBar = new FlxSprite().makeGraphic(FlxG.width, 56, FlxColor.BLACK);
		add(blackBar);

		grpWeekCharacters = new FlxTypedGroup<MenuCharacter>();

		grpLocks = new FlxTypedGroup<FlxSprite>();
		add(grpLocks);

		var num:Int = 0;
		var itemTargetY:Float = 0;
		for (i in 0...WeekData.weeksList.length)
		{
			var weekFile:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[i]);
			var isLocked:Bool = weekIsLocked(WeekData.weeksList[i]);
			if(!isLocked || !weekFile.hiddenUntilUnlocked)
			{
				loadedWeeks.push(weekFile);
				WeekData.setDirectoryFromWeek(weekFile);
				var weekThing:MenuItem = new MenuItem(0, bgSprite.y + 396, WeekData.weeksList[i]);
				weekThing.y += ((weekThing.height + 20) * num);
				weekThing.ID = num;
				weekThing.targetY = itemTargetY;
				itemTargetY += Math.max(weekThing.height, 110) + 10;
				grpWeekText.add(weekThing);

				weekThing.screenCenter(X);
				// weekThing.updateHitbox();

				// Needs an offset thingie
				if (isLocked)
				{
					var lock:FlxSprite = new FlxSprite(weekThing.width + 10 + weekThing.x);
					lock.antialiasing = ClientPrefs.data.antialiasing;
					lock.frames = ui_tex;
					lock.animation.addByPrefix('lock', 'lock');
					lock.animation.play('lock');
					lock.ID = num; // índice no menu, não na lista de weeks (há weeks escondidas)
					grpLocks.add(lock);
				}
				num++;
			}
		}

		WeekData.setDirectoryFromWeek(loadedWeeks[0]);
		var charArray:Array<String> = loadedWeeks[0].weekCharacters;
		for (char in 0...3)
		{
			var weekCharacterThing:MenuCharacter = new MenuCharacter((FlxG.width * 0.25) * (1 + char) - 150, charArray[char]);
			weekCharacterThing.y += 70;
			grpWeekCharacters.add(weekCharacterThing);
		}

		difficultySelectors = new FlxGroup();
		add(difficultySelectors);

		leftArrow = new FlxSprite(850, grpWeekText.members[0].y + 10);
		leftArrow.antialiasing = ClientPrefs.data.antialiasing;
		leftArrow.frames = ui_tex;
		leftArrow.animation.addByPrefix('idle', "arrow left");
		leftArrow.animation.addByPrefix('press', "arrow push left");
		leftArrow.animation.play('idle');
		difficultySelectors.add(leftArrow);

		Difficulty.resetList();
		if(lastDifficultyName == '')
		{
			lastDifficultyName = Difficulty.getDefault();
		}
		curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(lastDifficultyName)));
		
		sprDifficulty = new FlxSprite(0, leftArrow.y);
		sprDifficulty.antialiasing = ClientPrefs.data.antialiasing;
		difficultySelectors.add(sprDifficulty);

		rightArrow = new FlxSprite(leftArrow.x + 376, leftArrow.y);
		rightArrow.antialiasing = ClientPrefs.data.antialiasing;
		rightArrow.frames = ui_tex;
		rightArrow.animation.addByPrefix('idle', 'arrow right');
		rightArrow.animation.addByPrefix('press', "arrow push right", 24, false);
		rightArrow.animation.play('idle');
		difficultySelectors.add(rightArrow);

		add(bgYellow);
		add(bgSprite);

		// Cortina: duas metades amarelas + duas metades da imagem
		curtain = new FlxTypedGroup<FlxSprite>();
		for (i in 0...2)
			curtain.add(new FlxSprite(0, 56).makeGraphic(Math.ceil(FlxG.width / 2), 386, 0xFFF9CF51));
		for (i in 0...2)
			curtain.add(new FlxSprite(0, 56));
		add(curtain);

		add(grpWeekCharacters);

		tracksSprite = new FlxSprite(FlxG.width * 0.07 + 100, bgSprite.y + 425).loadGraphic(Paths.image('Menu_Tracks'));
		tracksSprite.antialiasing = ClientPrefs.data.antialiasing;
		tracksSprite.x -= tracksSprite.width/2;
		add(tracksSprite);

		txtTracklist = new FlxText(FlxG.width * 0.05, tracksSprite.y + 60, 0, "", 32);
		txtTracklist.alignment = CENTER;
		txtTracklist.font = Paths.font("vcr.ttf");
		txtTracklist.color = 0xFFe55777;
		add(txtTracklist);
		add(scoreText);
		add(txtWeekTitle);

		changeWeek();
		changeDifficulty();

		var offY:Float = grpWeekText.members[curWeek].targetY;
		for (item in grpWeekText.members)
			itemY.push(item.targetY - offY + 480);

		// A própria entrada substitui o fade padrão
		FlxTransitionableState.skipNextTransOut = true;
		super.create();

		captureHome();
		buildCurtain();
		poseIntro(0);
	}

	override function closeSubState() {
		persistentUpdate = true;
		changeWeek();
		super.closeSubState();
	}

	override function update(elapsed:Float)
	{
		if(WeekData.weeksList.length < 1)
		{
			if (controls.BACK && !movedBack && !selectedWeek)
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				movedBack = true;
				MusicBeatState.switchState(new MainMenuState());
			}
			super.update(elapsed);
			return;
		}

		// scoreText.setFormat(Paths.font("vcr.ttf"), 32);
		if(intendedScore != lerpScore)
		{
			lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 30)));
			if(Math.abs(intendedScore - lerpScore) < 10) lerpScore = intendedScore;
	
			scoreText.text = Language.getPhrase('week_score', 'WEEK SCORE: {1}', [lerpScore]);
		}

		// FlxG.watch.addQuick('font', scoreText.font);

		// limita o passo para um engasgo não "comer" a animação
		animTime += Math.min(elapsed, 1 / 30);

		var justSkipped:Bool = false;
		if (phase == INTRO && (controls.ACCEPT || controls.BACK))
		{
			animTime = INTRO_TIME;
			poseIntro(animTime);
			phase = IDLE;
			justSkipped = !controls.BACK; // ENTER só pula; voltar já sai
		}

		if (phase == IDLE && !justSkipped)
		{
			var changeDiff = false;
			if (controls.UI_UP_P)
			{
				changeWeek(-1);
				FlxG.sound.play(Paths.sound('scrollMenu'));
				changeDiff = true;
			}

			if (controls.UI_DOWN_P)
			{
				changeWeek(1);
				FlxG.sound.play(Paths.sound('scrollMenu'));
				changeDiff = true;
			}

			if(FlxG.mouse.wheel != 0)
			{
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
				changeWeek(-FlxG.mouse.wheel);
				changeDifficulty();
			}

			if (controls.UI_RIGHT)
				rightArrow.animation.play('press')
			else
				rightArrow.animation.play('idle');

			if (controls.UI_LEFT)
				leftArrow.animation.play('press');
			else
				leftArrow.animation.play('idle');

			if (controls.UI_RIGHT_P)
				changeDifficulty(1);
			else if (controls.UI_LEFT_P)
				changeDifficulty(-1);
			else if (changeDiff)
				changeDifficulty();

			if(FlxG.keys.justPressed.CONTROL)
			{
				persistentUpdate = false;
				openSubState(new GameplayChangersSubstate());
			}
			else if(controls.RESET)
			{
				persistentUpdate = false;
				openSubState(new ResetScoreSubState('', curDifficulty, '', curWeek));
				//FlxG.sound.play(Paths.sound('scrollMenu'));
			}
			else if (controls.ACCEPT)
				selectWeek();
		}

		if (controls.BACK && phase == IDLE)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			persistentUpdate = true;
			startPhase(EXITING);
		}

		super.update(elapsed);
		
		var offY:Float = grpWeekText.members[curWeek].targetY;
		for (num => item in grpWeekText.members)
		{
			itemY[num] = FlxMath.lerp(item.targetY - offY + 480, itemY[num], Math.exp(-elapsed * 10.2));
			item.y = itemY[num];
			item.visible = true;
		}

		switch (phase)
		{
			case INTRO:
				poseIntro(animTime);
				if (animTime >= INTRO_TIME) phase = IDLE;

			case EXITING:
				poseExit(animTime, 0);
				if (animTime >= EXIT_TIME) finishExit();

			case CONFIRMING:
				poseConfirm(animTime);
				if (animTime >= TEARDOWN_START + EXIT_TIME + 0.1) finishConfirm();

			default:
		}

		for (lock in grpLocks.members)
		{
			var item = grpWeekText.members[lock.ID];
			lock.y = item.y + item.height/2 - lock.height/2;
			lock.visible = item.visible;
			lock.alpha = (phase == CONFIRMING) ? item.alpha : 1;
		}
	}

	// ---------- animações ----------

	inline function progress(time:Float, delay:Float, duration:Float):Float
		return FlxMath.bound((time - delay) / duration, 0, 1);

	function startPhase(newPhase:MenuPhase)
	{
		captureHome();
		buildCurtain();
		phase = newPhase;
		animTime = 0;
	}

	function captureHome()
	{
		charHomeY = [for (char in grpWeekCharacters.members) char.y];
		tracksHomeX = tracksSprite.x;
		listHomeX = txtTracklist.x;
		leftHomeX = leftArrow.x;
		diffHomeX = sprDifficulty.x;
		rightHomeX = rightArrow.x;
	}

	function buildCurtain()
	{
		if (!hasBackground) return;

		for (i in 0...2)
		{
			var half:FlxSprite = curtain.members[2 + i];
			half.loadGraphic(bgSprite.graphic);
			half.antialiasing = bgSprite.antialiasing;
			var w:Float = half.frameWidth / 2;
			half.clipRect = new FlxRect(w * i, 0, w, half.frameHeight);
		}
	}

	// Em todas: 1 = no lugar, 0 = fora de cena
	function poseBar(p:Float)
	{
		var off:Float = -80 * (1 - p);
		blackBar.y = off;
		scoreText.y = 10 + off;
		txtWeekTitle.y = 10 + off;
	}

	function poseCurtain(p:Float)
	{
		var closed:Bool = (p >= 1);
		bgYellow.visible = closed;
		bgSprite.visible = closed && hasBackground;

		for (i => half in curtain.members)
		{
			var side:Int = (i % 2 == 0) ? -1 : 1;
			var homeX:Float = (i < 2) ? (i * FlxG.width / 2) : bgSprite.x;
			half.x = homeX + side * (FlxG.width / 2) * (1 - p);
			half.visible = !closed && (i < 2 || hasBackground);
		}
	}

	function poseCharacter(num:Int, p:Float)
		grpWeekCharacters.members[num].y = charHomeY[num] + (FlxG.height + 100) * (1 - p);

	function poseSides(p:Float)
	{
		var off:Float = 650 * (1 - p);
		tracksSprite.x = tracksHomeX - off;
		txtTracklist.x = listHomeX - off;
		leftArrow.x = leftHomeX + off;
		sprDifficulty.x = diffHomeX + off;
		rightArrow.x = rightHomeX + off;
	}

	function poseWeek(num:Int, p:Float)
	{
		var item:MenuItem = grpWeekText.members[num];
		// as weeks acima da atual ficam atrás do fundo; sem ele, precisam sumir
		if (num < curWeek) item.visible = false;
		else item.y = itemY[num] + (FlxG.height - 440) * (1 - p);
	}

	// posição na cascata, contando a partir da week selecionada
	inline function cascadeIndex(num:Int):Int
		return Std.int(FlxMath.bound(num - curWeek, 0, 5));

	function poseIntro(t:Float)
	{
		poseBar(FlxEase.quartOut(progress(t, 0, 0.35)));
		poseCurtain(FlxEase.cubeInOut(progress(t, 0.1, 0.45)));
		for (i in 0...grpWeekCharacters.length)
			poseCharacter(i, FlxEase.backOut(progress(t, 0.4 + i * 0.09, 0.45)));
		for (num in 0...grpWeekText.length)
			poseWeek(num, FlxEase.cubeOut(progress(t, 0.45 + cascadeIndex(num) * 0.07, 0.4)));
		poseSides(FlxEase.cubeOut(progress(t, 0.5, 0.45)));

		// batidinha quando a cortina fecha
		FlxG.camera.zoom = 1 + 0.015 * Math.sin(Math.PI * progress(t, 0.55, 0.25));
	}

	function poseExit(t:Float, selectedDelay:Float)
	{
		for (num in 0...grpWeekText.length)
		{
			var delay:Float = cascadeIndex(num) * 0.04;
			if (num == curWeek) delay = selectedDelay;
			poseWeek(num, 1 - FlxEase.cubeIn(progress(t, delay, 0.3)));
		}
		for (i in 0...grpWeekCharacters.length)
			poseCharacter(i, 1 - FlxEase.backIn(progress(t, 0.05 + i * 0.05, 0.4)));
		poseSides(1 - FlxEase.cubeIn(progress(t, 0.05, 0.3)));
		poseCurtain(1 - FlxEase.cubeInOut(progress(t, 0.25, 0.35)));
		poseBar(1 - FlxEase.cubeIn(progress(t, 0.4, 0.25)));
	}

	function poseConfirm(t:Float)
	{
		FlxG.camera.zoom = 1 + 0.08 * FlxEase.cubeOut(progress(t, 0, 0.7));

		var fade:Float = 1 - progress(t, 0.05, 0.3);
		for (num => item in grpWeekText.members)
			if (num != curWeek) item.alpha = 0.6 * fade;

		if (t >= TEARDOWN_START)
			poseExit(t - TEARDOWN_START, 0.3);
	}

	function finishExit()
	{
		phase = DONE;
		FlxTransitionableState.skipNextTransIn = true; // já está tudo fora de cena
		MusicBeatState.switchState(new MainMenuState());
	}

	function finishConfirm()
	{
		phase = DONE;
		#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
		FlxTransitionableState.skipNextTransIn = true;
		LoadingState.loadAndSwitchState(new PlayState(), true);
		FreeplayState.destroyFreeplayVocals();
	}

	var movedBack:Bool = false; // usado só na tela sem weeks
	var selectedWeek:Bool = false;

	function selectWeek()
	{
		if (!weekIsLocked(loadedWeeks[curWeek].fileName))
		{
			// We can't use Dynamic Array .copy() because that crashes HTML5, here's a workaround.
			var songArray:Array<String> = [];
			var leWeek:Array<Dynamic> = loadedWeeks[curWeek].songs;
			for (i in 0...leWeek.length) {
				songArray.push(leWeek[i][0]);
			}

			// Nevermind that's stupid lmao
			try
			{
				PlayState.storyPlaylist = songArray;
				PlayState.isStoryMode = true;
	
				var diffic = Difficulty.getFilePath(curDifficulty);
				if(diffic == null) diffic = '';
	
				PlayState.storyDifficulty = curDifficulty;
	
				Song.loadFromJson(PlayState.storyPlaylist[0].toLowerCase() + diffic, PlayState.storyPlaylist[0].toLowerCase());
				PlayState.campaignScore = 0;
				PlayState.campaignMisses = 0;
			}
			catch(e:Dynamic)
			{
				trace('ERROR! $e');
				return;
			}
			
			// só trava o menu depois que a música carregou sem erro
			selectedWeek = true;
			persistentUpdate = true;
			FlxG.sound.play(Paths.sound('confirmMenu'));
			if (ClientPrefs.data.flashing)
				FlxG.camera.flash(FlxColor.WHITE, 0.45);

			grpWeekText.members[curWeek].isFlashing = true;
			for (char in grpWeekCharacters.members)
			{
				if (char.character != '' && char.hasConfirmAnimation)
					char.animation.play('confirm');
			}

			var directory = StageData.forceNextDirectory;
			LoadingState.loadNextDirectory();
			StageData.forceNextDirectory = directory;

			@:privateAccess
			if(PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
			{
				trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
				Paths.freeGraphicsFromMemory();
			}
			LoadingState.prepareToSong();
			startPhase(CONFIRMING);
			
			#if (MODS_ALLOWED && DISCORD_ALLOWED)
			DiscordClient.loadModRPC();
			#end
		}
		else FlxG.sound.play(Paths.sound('cancelMenu'));
	}

	function changeDifficulty(change:Int = 0):Void
	{
		curDifficulty += change;

		if (curDifficulty < 0)
			curDifficulty = Difficulty.list.length-1;
		if (curDifficulty >= Difficulty.list.length)
			curDifficulty = 0;

		WeekData.setDirectoryFromWeek(loadedWeeks[curWeek]);

		var diff:String = Difficulty.getString(curDifficulty, false);
		var newImage:FlxGraphic = Paths.image('menudifficulties/' + Paths.formatToSongPath(diff));
		//trace(Mods.currentModDirectory + ', menudifficulties/' + Paths.formatToSongPath(diff));

		if(sprDifficulty.graphic != newImage)
		{
			sprDifficulty.loadGraphic(newImage);
			sprDifficulty.x = leftArrow.x + 60;
			sprDifficulty.x += (308 - sprDifficulty.width) / 3;
			sprDifficulty.alpha = 0;
			sprDifficulty.y = leftArrow.y - sprDifficulty.height + 50;

			FlxTween.cancelTweensOf(sprDifficulty);
			FlxTween.tween(sprDifficulty, {y: sprDifficulty.y + 30, alpha: 1}, 0.07);
		}
		lastDifficultyName = diff;

		#if !switch
		intendedScore = Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}

	var lerpScore:Int = 49324858;
	var intendedScore:Int = 0;

	function changeWeek(change:Int = 0):Void
	{
		curWeek += change;

		if (curWeek >= loadedWeeks.length)
			curWeek = 0;
		if (curWeek < 0)
			curWeek = loadedWeeks.length - 1;

		var leWeek:WeekData = loadedWeeks[curWeek];
		WeekData.setDirectoryFromWeek(leWeek);

		var leName:String = Language.getPhrase('storyname_${leWeek.fileName}', leWeek.storyName);
		txtWeekTitle.text = leName.toUpperCase();
		txtWeekTitle.x = FlxG.width - (txtWeekTitle.width + 10);

		var unlocked:Bool = !weekIsLocked(leWeek.fileName);
		for (num => item in grpWeekText.members)
		{
			item.alpha = 0.6;
			if (num - curWeek == 0 && unlocked)
				item.alpha = 1;
		}

		bgSprite.visible = true;
		hasBackground = true;
		var assetName:String = leWeek.weekBackground;
		if(assetName == null || assetName.length < 1) {
			bgSprite.visible = false;
			hasBackground = false;
		} else {
			bgSprite.loadGraphic(Paths.image('menubackgrounds/menu_' + assetName));
		}
		PlayState.storyWeek = curWeek;

		Difficulty.loadFromWeek();
		difficultySelectors.visible = unlocked;

		if(Difficulty.list.contains(Difficulty.getDefault()))
			curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(Difficulty.getDefault())));
		else
			curDifficulty = 0;

		var newPos:Int = Difficulty.list.indexOf(lastDifficultyName);
		//trace('Pos of ' + lastDifficultyName + ' is ' + newPos);
		if(newPos > -1)
		{
			curDifficulty = newPos;
		}
		updateText();
	}

	function weekIsLocked(name:String):Bool {
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		return (!leWeek.startUnlocked && leWeek.weekBefore.length > 0 && (!weekCompleted.exists(leWeek.weekBefore) || !weekCompleted.get(leWeek.weekBefore)));
	}

	function updateText()
	{
		var weekArray:Array<String> = loadedWeeks[curWeek].weekCharacters;
		for (i in 0...grpWeekCharacters.length) {
			grpWeekCharacters.members[i].changeCharacter(weekArray[i]);
		}

		var leWeek:WeekData = loadedWeeks[curWeek];
		var stringThing:Array<String> = [];
		for (i in 0...leWeek.songs.length) {
			stringThing.push(leWeek.songs[i][0]);
		}

		txtTracklist.text = '';
		for (i in 0...stringThing.length)
		{
			txtTracklist.text += stringThing[i] + '\n';
		}

		txtTracklist.text = txtTracklist.text.toUpperCase();

		txtTracklist.screenCenter(X);
		txtTracklist.x -= FlxG.width * 0.35;

		#if !switch
		intendedScore = Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}
}

private enum MenuPhase
{
	INTRO;
	IDLE;
	EXITING;
	CONFIRMING;
	DONE;
}
