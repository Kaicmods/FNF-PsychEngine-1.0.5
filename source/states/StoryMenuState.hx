package states;

import backend.WeekData;
import backend.Highscore;
import backend.Song;

import flixel.group.FlxGroup;
import flixel.graphics.FlxGraphic;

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

	var bgColorSprite:FlxSprite;
	var accentBar:FlxSprite;
	var txtCounter:FlxText;
	var grpProps:FlxTypedGroup<FlxSprite>;
	var propsWeek:String = null;
	var slides:Array<{obj:FlxSprite, x:Float, y:Float}> = [];
	var inputLocked:Bool = true;
	var leaving:Bool = false;
	var currentColor:FlxColor = 0xFFF9CF51;

	var difficultySelectors:FlxGroup;
	var sprDifficulty:FlxSprite;
	var leftArrow:FlxSprite;
	var rightArrow:FlxSprite;

	var loadedWeeks:Array<WeekData> = [];

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		persistentUpdate = persistentDraw = true;
		PlayState.isStoryMode = true;
		WeekData.reloadWeekFiles(true);

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("No menu de campanha", null);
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
		var bgYellow:FlxSprite = new FlxSprite(0, 56).makeGraphic(FlxG.width, 386, FlxColor.WHITE);
		bgYellow.color = currentColor;
		bgColorSprite = bgYellow;
		bgSprite = new FlxSprite(0, 56);

		grpWeekText = new FlxTypedGroup<MenuItem>();
		add(grpWeekText);

		var blackBarThingie:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 56, FlxColor.BLACK);
		add(blackBarThingie);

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
					lock.ID = i;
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
		grpProps = new FlxTypedGroup<FlxSprite>();
		add(grpProps);
		add(grpWeekCharacters);

		accentBar = new FlxSprite(0, 442).makeGraphic(FlxG.width, 6, FlxColor.WHITE);
		accentBar.color = currentColor;
		add(accentBar);

		var panel:FlxSprite = new FlxSprite(FlxG.width * 0.15 - 160, 466).makeGraphic(320, 240, 0xFF17171F);
		add(panel);
		slide(panel, -600, 0);

		var tracksSprite:FlxSprite = new FlxSprite(FlxG.width * 0.07 + 100, bgSprite.y + 425).loadGraphic(Paths.image('Menu_Tracks'));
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

		txtCounter = new FlxText(0, 14, FlxG.width, '', 24);
		txtCounter.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.GRAY, CENTER);
		add(txtCounter);

		changeWeek();
		changeDifficulty();

		// topo desce
		slide(blackBarThingie, 0, -100);
		slide(scoreText, 0, -100);
		slide(txtWeekTitle, 0, -100);
		slide(txtCounter, 0, -100);
		// cortina do fundo
		slide(bgColorSprite, -FlxG.width, 0);
		slide(accentBar, FlxG.width, 0);
		// músicas pela esquerda, dificuldade pela direita
		slide(tracksSprite, -600, 0);
		slide(txtTracklist, -600, 0);
		slide(leftArrow, 600, 0);
		slide(rightArrow, 600, 0);
		slide(sprDifficulty, 600, 0);
		for (i => char in grpWeekCharacters.members) slide(char, (i - 1) * 500, i == 1 ? 500 : 0);

		FlxTransitionableState.skipNextTransOut = true; // sem o fade preto: a animação é a entrada
		super.create();
		playIntro();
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

		if (!movedBack && !selectedWeek && !inputLocked)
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

		if (controls.BACK && !movedBack && !selectedWeek && !inputLocked)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			movedBack = true;
			playOutro();
			new FlxTimer().start(0.55, function(_) MusicBeatState.switchState(new MainMenuState()));
		}

		super.update(elapsed);
		
		var offY:Float = grpWeekText.members[curWeek].targetY;
		for (num => item in grpWeekText.members)
		{
			if(!leaving) item.y = FlxMath.lerp(item.targetY - offY + 480, item.y, Math.exp(-elapsed * 10.2));
			var size:Float = FlxMath.lerp(num == curWeek ? 1 : 0.8, item.scale.x, Math.exp(-elapsed * 12));
			item.scale.set(size, size);
		}

		for (num => lock in grpLocks.members)
			lock.y = grpWeekText.members[lock.ID].y + grpWeekText.members[lock.ID].height/2 - lock.height/2;
	}

	var movedBack:Bool = false;
	var selectedWeek:Bool = false;
	var stopspamming:Bool = false;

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

			// confere os charts antes de começar: sem isso o jogo entra com SONG nulo e trava
			var missing:Array<String> = [];
			var postfix:String = Difficulty.getFilePath(curDifficulty);
			if(postfix == null) postfix = '';
			for (song in songArray)
			{
				var name:String = song.toLowerCase();
				var ok:Bool = false;
				try ok = Song.getChart(name + postfix, name) != null
				catch(e:Dynamic) trace('ERROR! chart $name$postfix: $e');
				if(!ok) missing.push('data/$name/$name$postfix.json');
			}
			if(missing.length > 0 || songArray.length < 1)
			{
				showError('CHART NAO ENCONTRADO:\n' + missing.join('\n'));
				return;
			}

			try
			{
				PlayState.storyPlaylist = songArray;
				PlayState.isStoryMode = true;
				selectedWeek = true;
	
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
				selectedWeek = false; // não trava o menu se a música faltar
				return;
			}
			
			if (stopspamming == false)
			{
				FlxG.sound.play(Paths.sound('confirmMenu'));

				grpWeekText.members[curWeek].isFlashing = true;
				for (prop in grpProps.members)
					if(prop.animation.getByName('confirm') != null) prop.animation.play('confirm');
				for (char in grpWeekCharacters.members)
				{
					if (char.character != '' && char.hasConfirmAnimation)
					{
						char.animation.play('confirm');
					}
				}
				stopspamming = true;

				if(ClientPrefs.data.flashing) FlxG.camera.flash(0x88FFFFFF, 0.4);
				FlxTween.tween(FlxG.camera, {zoom: 1.08}, 0.5, {ease: FlxEase.quartOut});
				for (num => item in grpWeekText.members)
					if(num != curWeek) FlxTween.tween(item, {alpha: 0}, 0.25);
				new FlxTimer().start(0.6, function(_)
				{
					playOutro();
					FlxTween.tween(FlxG.camera, {zoom: 1}, 0.4, {ease: FlxEase.quadIn});
				});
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
			new FlxTimer().start(1, function(tmr:FlxTimer)
			{
				#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
				LoadingState.loadAndSwitchState(new PlayState(), true);
				FreeplayState.destroyFreeplayVocals();
			});
			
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
		var assetName:String = leWeek.weekBackground;
		if(assetName == null || assetName.length < 1) {
			bgSprite.visible = false;
		} else {
			bgSprite.loadGraphic(Paths.image('menubackgrounds/menu_' + assetName));
		}
		PlayState.storyWeek = curWeek;

		var newColor:FlxColor = 0xFFF9CF51;
		if(leWeek.bgColor != null)
		{
			var parsed:Null<FlxColor> = FlxColor.fromString(leWeek.bgColor);
			if(parsed != null) newColor = parsed;
		}
		if(newColor != currentColor)
		{
			FlxTween.cancelTweensOf(bgColorSprite);
			FlxTween.cancelTweensOf(accentBar);
			FlxTween.color(bgColorSprite, 0.35, bgColorSprite.color, newColor);
			FlxTween.color(accentBar, 0.35, accentBar.color, newColor);
			currentColor = newColor;
		}
		txtCounter.text = '${curWeek + 1} / ${loadedWeeks.length}';
		loadProps(leWeek);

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

	var errorText:FlxText;
	function showError(message:String)
	{
		FlxG.sound.play(Paths.sound('cancelMenu'));
		if(errorText == null)
		{
			errorText = new FlxText(40, 0, FlxG.width - 80, '', 28);
			errorText.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, CENTER);
			errorText.setBorderStyle(OUTLINE, FlxColor.BLACK, 3);
			add(errorText);
		}
		errorText.text = message;
		errorText.screenCenter(Y);
		errorText.alpha = 1;
		FlxTween.cancelTweensOf(errorText);
		FlxTween.tween(errorText, {alpha: 0}, 0.5, {startDelay: 5});
	}

	// ---------- animações de entrada e saída ----------
	function slide(obj:FlxSprite, x:Float, y:Float)
		slides.push({obj: obj, x: x, y: y});

	function playIntro()
	{
		for (num => item in grpWeekText.members)
			item.y = FlxG.height + 150 + num * 120;

		for (i => data in slides)
		{
			var obj:FlxSprite = data.obj;
			var endX:Float = obj.x;
			obj.x += data.x;
			var values:Dynamic = {x: endX};
			if(data.y != 0) // só mexe no Y quando precisa (a dificuldade tem tween próprio)
			{
				Reflect.setField(values, 'y', obj.y);
				obj.y += data.y;
			}
			FlxTween.tween(obj, values, 0.55, {ease: FlxEase.backOut, startDelay: Math.min(i * 0.025, 0.3)});
		}

		for (i => prop in grpProps.members)
		{
			FlxTween.cancelTweensOf(prop);
			var endX:Float = prop.x + 30;
			var endY:Float = prop.y;
			var endAlpha:Float = week().props[i] == null || week().props[i].alpha == null ? 1 : week().props[i].alpha;
			prop.x = endX;
			prop.y = endY + 450;
			prop.alpha = 0;
			FlxTween.tween(prop, {y: endY, alpha: endAlpha}, 0.6, {ease: FlxEase.backOut, startDelay: 0.2 + i * 0.08});
		}

		new FlxTimer().start(0.75, function(_) inputLocked = false);
	}

	inline function week():WeekData
		return loadedWeeks[curWeek];

	function playOutro()
	{
		leaving = true;
		for (data in slides)
		{
			FlxTween.cancelTweensOf(data.obj);
			FlxTween.tween(data.obj, {x: data.obj.x + data.x, y: data.obj.y + data.y}, 0.4, {ease: FlxEase.backIn});
		}
		for (i => prop in grpProps.members)
		{
			FlxTween.cancelTweensOf(prop);
			FlxTween.tween(prop, {y: prop.y + 450, alpha: 0}, 0.4, {ease: FlxEase.backIn, startDelay: i * 0.04});
		}
		for (num => item in grpWeekText.members)
			FlxTween.tween(item, {y: FlxG.height + 150}, 0.4, {ease: FlxEase.backIn, startDelay: Math.min(Math.abs(num - curWeek) * 0.04, 0.12)});
	}

	// props do V-Slice (imagens do topo)
	function loadProps(week:WeekData)
	{
		if(propsWeek == week.fileName) return;
		propsWeek = week.fileName;

		for (old in grpProps.members)
			if(old != null)
			{
				FlxTween.cancelTweensOf(old);
				old.destroy();
			}
		grpProps.clear();
		if(week.props == null) return;

		for (i => data in week.props)
		{
			var path:String = data.assetPath;
			if(path == null || !Paths.fileExists('images/$path.png', IMAGE)) continue;

			var offsets:Array<Float> = data.offsets == null ? [0, 0] : data.offsets;
			var x:Float = offsets[0] + FlxG.width * 0.25 * i;
			var prop:FlxSprite = new FlxSprite(x - 30, offsets[1]);
			var anims:Array<Dynamic> = data.animations;
			if(anims != null && anims.length > 0)
			{
				prop.frames = Paths.getSparrowAtlas(path);
				for (anim in anims)
				{
					var fps:Int = anim.frameRate == null ? 24 : Std.int(anim.frameRate);
					var indices:Array<Int> = anim.frameIndices;
					var loop:Bool = anim.name != 'confirm';
					if(indices != null && indices.length > 0)
						prop.animation.addByIndices(anim.name, anim.prefix, indices, '', fps, loop);
					else
						prop.animation.addByPrefix(anim.name, anim.prefix, fps, loop);
				}
				var first:String = anims[0].name;
				for (anim in anims)
					if(anim.name == 'idle' || anim.name == 'danceLeft') first = anim.name;
				prop.animation.play(first);
			}
			else prop.loadGraphic(Paths.image(path));

			var scale:Float = data.scale == null ? 1 : data.scale;
			if(data.isPixel == true) scale *= 6;
			prop.scale.set(scale, scale);
			prop.updateHitbox();
			prop.antialiasing = data.isPixel != true && ClientPrefs.data.antialiasing;
			prop.alpha = 0;
			grpProps.add(prop);
			FlxTween.tween(prop, {x: x, alpha: data.alpha == null ? 1.0 : data.alpha}, 0.25);
		}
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

		txtTracklist.text = StringTools.replace(txtTracklist.text.toUpperCase(), '-', ' ');
		txtTracklist.size = stringThing.length > 4 ? 22 : 30;

		txtTracklist.screenCenter(X);
		txtTracklist.x -= FlxG.width * 0.35;

		#if !switch
		intendedScore = Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}
}
