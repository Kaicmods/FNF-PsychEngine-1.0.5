package states;

import backend.WeekData;
import backend.Highscore;
import backend.Song;

import objects.HealthIcon;
import objects.MusicPlayer;

import options.GameplayChangersSubstate;
import substates.ResetScoreSubState;

import flixel.math.FlxMath;
import flixel.util.FlxDestroyUtil;

import openfl.utils.Assets;

import haxe.Json;

class FreeplayState extends MusicBeatState
{
	var songs:Array<SongMetadata> = [];


	var selector:FlxText;
	private static var curSelected:Int = 0;
	var lerpSelected:Float = 0;
	var curDifficulty:Int = -1;
	private static var lastDifficultyName:String = Difficulty.getDefault();

	var scoreBG:FlxSprite;
	var scoreText:FlxText;
	var diffText:FlxText;
	var lerpScore:Int = 0;
	var lerpRating:Float = 0;
	var intendedScore:Int = 0;
	var intendedRating:Float = 0;

	private var grpSongs:FlxTypedGroup<Alphabet>;
	private var curPlaying:Bool = false;

	private var iconArray:Array<HealthIcon> = [];
	private var songItems:Array<Alphabet> = [];
	private var grpIcons:FlxTypedGroup<HealthIcon>;

	var bg:FlxSprite;
	var intendedColor:Int;

	var missingTextBG:FlxSprite;
	var missingText:FlxText;

	var bottomString:String;
	var bottomText:FlxText;
	var bottomBG:FlxSprite;

	var player:MusicPlayer;

	var starting:Bool = false;
	var searching:Bool = false;
	var searchCooldown:Int = 0;
	var query:String = '';
	var searchText:FlxText;
	var searchCount:FlxText;
	var searchHighlight:FlxSprite;
	var searchRows:Array<FlxText> = [];
	var searchMods:Array<FlxText> = [];
	var searchParts:Array<FlxSprite> = [];
	static inline var SEARCH_ROWS:Int = 8;

	var scrollTrack:FlxSprite;
	var scrollThumb:FlxSprite;
	var draggingBar:Bool = false;
	static inline var BAR_TOP:Float = 100;

	function createScrollBar()
	{
		scrollTrack = new FlxSprite(FlxG.width - 24, BAR_TOP).makeGraphic(14, Std.int(FlxG.height - BAR_TOP - 50), FlxColor.BLACK);
		scrollTrack.alpha = 0.6;
		scrollTrack.scrollFactor.set();
		add(scrollTrack);
		scrollThumb = new FlxSprite(scrollTrack.x, BAR_TOP).makeGraphic(14, 60, FlxColor.WHITE);
		scrollThumb.scrollFactor.set();
		add(scrollThumb);
		FlxG.mouse.visible = true;
	}

	function updateScrollBar()
	{
		if(scrollThumb == null || songs.length < 2) return;

		var space:Float = scrollTrack.height - scrollThumb.height;
		if(FlxG.mouse.justPressed && !player.playingMusic
			&& FlxG.mouse.screenX >= scrollTrack.x - 12
			&& FlxG.mouse.screenY >= BAR_TOP && FlxG.mouse.screenY <= BAR_TOP + scrollTrack.height)
			draggingBar = true;
		if(!FlxG.mouse.pressed) draggingBar = false;

		if(draggingBar)
		{
			var percent:Float = FlxMath.bound((FlxG.mouse.screenY - BAR_TOP - scrollThumb.height / 2) / space, 0, 1);
			var target:Int = Math.round(percent * (songs.length - 1));
			if(target != curSelected)
			{
				lerpSelected = target;
				changeSelection(target - curSelected, false);
			}
		}
		scrollThumb.y = BAR_TOP + space * (curSelected / (songs.length - 1));
	}

	override function create()
	{
		//Paths.clearStoredMemory();
		//Paths.clearUnusedMemory();
		
		persistentUpdate = true;
		PlayState.isStoryMode = false;
		PlayState.watchRequest = false;
		#if MODS_ALLOWED
		// já roda na abertura do jogo (TitleState); aqui só pega mods novos
		backend.ModImporter.run('mods');
		#end
		WeekData.reloadWeekFiles(false);

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("No Freeplay", null);
		#end

		if(WeekData.weeksList.length < 1)
		{
			FlxTransitionableState.skipNextTransIn = true;
			persistentUpdate = false;
			MusicBeatState.switchState(new states.ErrorState("NO WEEKS ADDED FOR FREEPLAY\n\nPress ACCEPT to go to the Week Editor Menu.\nPress BACK to return to Main Menu.",
				function() MusicBeatState.switchState(new states.editors.WeekEditorState()),
				function() MusicBeatState.switchState(new states.MainMenuState())));
			return;
		}

		// nomes de todas as músicas, para juntar "x-erect" dentro de "x"
		var allSongs:Array<String> = [];
		for (weekName in WeekData.weeksList)
			for (song in WeekData.weeksLoaded.get(weekName).songs)
				allSongs.push(Paths.formatToSongPath(song[0]));

		for (i in 0...WeekData.weeksList.length)
		{
			if(weekIsLocked(WeekData.weeksList[i])) continue;

			var leWeek:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[i]);

			WeekData.setDirectoryFromWeek(leWeek);
			for (song in leWeek.songs)
			{
				var colors:Array<Int> = song[2];
				if(colors == null || colors.length < 3)
					colors = [146, 113, 253];
				// a versão Erect aparece como dificuldade da música normal
				var path:String = Paths.formatToSongPath(song[0]);
				if(StringTools.endsWith(path, '-erect') && allSongs.indexOf(path.substr(0, path.length - 6)) >= 0) continue;
				addSong(song[0], i, song[1], FlxColor.fromRGB(colors[0], colors[1], colors[2]));
			}
		}
		songs = backend.FreeplayLibrary.apply(songs); // filtro e ordem escolhidos
		if(curSelected >= songs.length) curSelected = 0;
		Mods.loadTopMod();

		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		add(bg);
		bg.screenCenter();

		grpSongs = new FlxTypedGroup<Alphabet>();
		add(grpSongs);

		// textos e ícones são criados só quando aparecem na tela (ver createSongItem)
		grpIcons = new FlxTypedGroup<HealthIcon>();
		add(grpIcons);
		createHearts();
		songItems = [];
		iconArray = [];
		_lastVisibles = [];
		WeekData.setDirectoryFromWeek();

		scoreText = new FlxText(FlxG.width * 0.7, 5, 0, "", 32);
		scoreText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, RIGHT);

		scoreBG = new FlxSprite(scoreText.x - 6, 0).makeGraphic(1, 66, 0xFF000000);
		scoreBG.alpha = 0.6;
		add(scoreBG);

		diffText = new FlxText(scoreText.x, scoreText.y + 36, 0, "", 24);
		diffText.font = scoreText.font;
		add(diffText);

		add(scoreText);


		missingTextBG = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		missingTextBG.alpha = 0.6;
		missingTextBG.visible = false;
		add(missingTextBG);
		
		missingText = new FlxText(50, 0, FlxG.width - 100, '', 24);
		missingText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		missingText.scrollFactor.set();
		missingText.visible = false;
		add(missingText);

		if(curSelected >= songs.length) curSelected = 0;
		bg.color = songs[curSelected].color;
		intendedColor = bg.color;
		lerpSelected = curSelected;

		curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(lastDifficultyName)));

		bottomBG = new FlxSprite(0, FlxG.height - 26).makeGraphic(FlxG.width, 26, 0xFF000000);
		bottomBG.alpha = 0.6;
		add(bottomBG);

		var leText:String = Language.getPhrase("freeplay_tip", "Press SPACE to listen to the Song / Press CTRL to open the Gameplay Changers Menu / Press RESET to Reset your Score and Accuracy.") + ' / ' + Language.getPhrase('search_tip', 'TAB: Search');
		bottomString = leText;
		var size:Int = 16;
		bottomText = new FlxText(bottomBG.x, bottomBG.y + 4, FlxG.width, leText, size);
		bottomText.setFormat(Paths.font("vcr.ttf"), size, FlxColor.WHITE, CENTER);
		bottomText.scrollFactor.set();
		createScrollBar();
		showLastResult();

		infoText = new FlxText(10, FlxG.height - 114, 700, '', 18);
		infoText.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		infoText.scrollFactor.set();
		add(infoText);
		add(bottomText);

		var filterText:FlxText = new FlxText(10, 8, 0, '< Q   ' + backend.FreeplayLibrary.filterName() + '   E >', 24);
		filterText.setFormat(Paths.font('vcr.ttf'), 24, 0xFFFFD500, LEFT, OUTLINE, FlxColor.BLACK);
		filterText.scrollFactor.set();
		add(filterText);
		
		player = new MusicPlayer(this);
		add(player);
		
		changeSelection();
		updateTexts();
		super.create();
	}

	override function closeSubState()
	{
		changeSelection(0, false);
		persistentUpdate = true;
		super.closeSubState();
	}

	public function addSong(songName:String, weekNum:Int, songCharacter:String, color:Int)
	{
		songs.push(new SongMetadata(songName, weekNum, songCharacter, color));
	}

	function weekIsLocked(name:String):Bool
	{
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		return (!leWeek.startUnlocked && leWeek.weekBefore.length > 0 && (!StoryMenuState.weekCompleted.exists(leWeek.weekBefore) || !StoryMenuState.weekCompleted.get(leWeek.weekBefore)));
	}

	var instPlaying:Int = -1;
	public static var vocals:FlxSound = null;
	public static var opponentVocals:FlxSound = null;
	var holdTime:Float = 0;

	var stopMusicPlay:Bool = false;
	override function update(elapsed:Float)
	{
		if(WeekData.weeksList.length < 1)
			return;

		if(starting)
		{
			super.update(elapsed);
			return;
		}
		if(searching || searchCooldown > 0)
		{
			if(searchCooldown > 0) searchCooldown--;
			updateTexts(elapsed);
			super.update(elapsed);
			return;
		}
		if(updateReplayList())
		{
			updateTexts(elapsed);
			super.update(elapsed);
			return;
		}
		if(updateLibrary(elapsed)) return;
		if(FlxG.keys.justPressed.F4 && !player.playingMusic && songs.length > 1) // música aleatória
			changeSelection((FlxG.random.int(1, songs.length - 1)), true);
		updateScrollBar();

		if(FlxG.keys.justPressed.TAB && !player.playingMusic)
		{
			openSearch();
			return;
		}

		if (FlxG.sound.music.volume < 0.7)
			FlxG.sound.music.volume += 0.5 * elapsed;

		lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 24)));
		lerpRating = FlxMath.lerp(intendedRating, lerpRating, Math.exp(-elapsed * 12));

		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;
		if (Math.abs(lerpRating - intendedRating) <= 0.01)
			lerpRating = intendedRating;

		var ratingSplit:Array<String> = Std.string(CoolUtil.floorDecimal(lerpRating * 100, 2)).split('.');
		if(ratingSplit.length < 2) //No decimals, add an empty space
			ratingSplit.push('');
		
		while(ratingSplit[1].length < 2) //Less than 2 decimals in it, add decimals then
			ratingSplit[1] += '0';

		var shiftMult:Int = 1;
		if(FlxG.keys.pressed.SHIFT) shiftMult = 3;

		if (!player.playingMusic)
		{
			scoreText.text = Language.getPhrase('personal_best', 'PERSONAL BEST: {1} ({2}%)', [lerpScore, ratingSplit.join('.')]);
			positionHighscore();
			
			if(songs.length > 1)
			{
				if(FlxG.keys.justPressed.HOME)
				{
					curSelected = 0;
					changeSelection();
					holdTime = 0;	
				}
				else if(FlxG.keys.justPressed.END)
				{
					curSelected = songs.length - 1;
					changeSelection();
					holdTime = 0;	
				}
				if (controls.UI_UP_P)
				{
					changeSelection(-shiftMult);
					holdTime = 0;
				}
				if (controls.UI_DOWN_P)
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
						changeSelection((checkNewHold - checkLastHold) * (controls.UI_UP ? -shiftMult : shiftMult));
				}

				if(FlxG.mouse.wheel != 0)
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.2);
					changeSelection(-shiftMult * FlxG.mouse.wheel, false);
				}
			}

			if (controls.UI_LEFT_P)
			{
				changeDiff(-1);
				_updateSongLastDifficulty();
			}
			else if (controls.UI_RIGHT_P)
			{
				changeDiff(1);
				_updateSongLastDifficulty();
			}
		}

		if (controls.BACK)
		{
			if (player.playingMusic)
			{
				FlxG.sound.music.stop();
				destroyFreeplayVocals();
				FlxG.sound.music.volume = 0;
				instPlaying = -1;

				player.playingMusic = false;
				player.switchPlayMusic();

				FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
				FlxTween.tween(FlxG.sound.music, {volume: 1}, 1);
			}
			else 
			{
				persistentUpdate = false;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				MusicBeatState.switchState(new MainMenuState());
			}
		}

		if(FlxG.keys.justPressed.CONTROL && !player.playingMusic)
		{
			persistentUpdate = false;
			openSubState(new GameplayChangersSubstate());
		}
		else if(FlxG.keys.justPressed.SPACE)
		{
			if(instPlaying != curSelected && !player.playingMusic)
			{
				destroyFreeplayVocals();
				FlxG.sound.music.volume = 0;

				Mods.currentModDirectory = songs[curSelected].folder;
				var previewSong:String = chartFolder();
				var poop:String = Highscore.formatSong(previewSong, curDifficulty);
				Song.loadFromJson(poop, previewSong);
				if (PlayState.SONG.needsVoices)
				{
					vocals = new FlxSound();
					try
					{
						var playerVocals:String = getVocalFromCharacter(PlayState.SONG.player1);
						var loadedVocals = Paths.voices(PlayState.SONG.song, (playerVocals != null && playerVocals.length > 0) ? playerVocals : 'Player');
						if(loadedVocals == null) loadedVocals = Paths.voices(PlayState.SONG.song);
						
						if(loadedVocals != null && loadedVocals.length > 0)
						{
							vocals.loadEmbedded(loadedVocals);
							FlxG.sound.list.add(vocals);
							vocals.persist = vocals.looped = true;
							vocals.volume = 0.8;
							vocals.play();
							vocals.pause();
						}
						else vocals = FlxDestroyUtil.destroy(vocals);
					}
					catch(e:Dynamic)
					{
						vocals = FlxDestroyUtil.destroy(vocals);
					}
					
					opponentVocals = new FlxSound();
					try
					{
						//trace('please work...');
						var oppVocals:String = getVocalFromCharacter(PlayState.SONG.player2);
						var loadedVocals = Paths.voices(PlayState.SONG.song, (oppVocals != null && oppVocals.length > 0) ? oppVocals : 'Opponent');
						
						if(loadedVocals != null && loadedVocals.length > 0)
						{
							opponentVocals.loadEmbedded(loadedVocals);
							FlxG.sound.list.add(opponentVocals);
							opponentVocals.persist = opponentVocals.looped = true;
							opponentVocals.volume = 0.8;
							opponentVocals.play();
							opponentVocals.pause();
							//trace('yaaay!!');
						}
						else opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
					}
					catch(e:Dynamic)
					{
						//trace('FUUUCK');
						opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
					}
				}

				FlxG.sound.playMusic(Paths.inst(PlayState.SONG.song), 0.8);
				FlxG.sound.music.pause();
				instPlaying = curSelected;

				player.playingMusic = true;
				player.curTime = 0;
				player.switchPlayMusic();
				player.pauseOrResume(true);
			}
			else if (instPlaying == curSelected && player.playingMusic)
			{
				player.pauseOrResume(!player.playing);
			}
		}
		else if ((controls.ACCEPT || replayChosen) && !player.playingMusic)
		{
			persistentUpdate = false;
			var songLowercase:String = chartFolder();
			var poop:String = Highscore.formatSong(songLowercase, curDifficulty);

			try
			{
				Song.loadFromJson(poop, songLowercase);
				PlayState.isStoryMode = false;
				PlayState.storyDifficulty = curDifficulty;

				trace('CURRENT WEEK: ' + WeekData.getWeekFileName());
			}
			catch(e:haxe.Exception)
			{
				trace('ERROR! ${e.message}');

				var errorStr:String = e.message;
				if(errorStr.contains('There is no TEXT asset with an ID of')) errorStr = 'Missing file: ' + errorStr.substring(errorStr.indexOf(songLowercase), errorStr.length-1); //Missing chart
				else errorStr += '\n\n' + e.stack;

				missingText.text = 'ERROR WHILE LOADING CHART:\n$errorStr';
				missingText.screenCenter(Y);
				missingText.visible = true;
				missingTextBG.visible = true;
				FlxG.sound.play(Paths.sound('cancelMenu'));

				updateTexts(elapsed);
				super.update(elapsed);
				return;
			}

			@:privateAccess
			if(PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
			{
				trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
				Paths.freeGraphicsFromMemory();
			}
			PlayState.watchRequest = replayChosen;
			backend.FreeplayLibrary.played(songs[curSelected]);
			playStartAnimation(function()
			{
				LoadingState.prepareToSong();
				LoadingState.loadAndSwitchState(new PlayState());
				#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
				stopMusicPlay = true;

				destroyFreeplayVocals();
				#if (MODS_ALLOWED && DISCORD_ALLOWED)
				DiscordClient.loadModRPC();
				#end
			});
			return;
		}
		else if(controls.RESET && !player.playingMusic)
		{
			persistentUpdate = false;
			openSubState(new ResetScoreSubState(songs[curSelected].songName, curDifficulty, songs[curSelected].songCharacter));
			FlxG.sound.play(Paths.sound('scrollMenu'));
		}

		updateTexts(elapsed);
		super.update(elapsed);
	}
	
	function playStartAnimation(onDone:Void->Void)
	{
		starting = true;
		for (heart in hearts) heart.visible = false;
		FlxG.sound.play(Paths.sound('confirmMenu'));
		FlxG.camera.flash(0x88FFFFFF, 0.4);

		for (i in _lastVisibles)
		{
			if(i == curSelected)
			{
				flixel.effects.FlxFlicker.flicker(songItems[i], 0.8, 0.06, true);
				flixel.tweens.FlxTween.tween(songItems[i], {x: songItems[i].x + 120}, 0.7, {ease: flixel.tweens.FlxEase.backOut});
			}
			else
			{
				flixel.tweens.FlxTween.tween(songItems[i], {x: -900, alpha: 0}, 0.5, {ease: flixel.tweens.FlxEase.backIn});
				flixel.tweens.FlxTween.tween(iconArray[i], {alpha: 0}, 0.3);
			}
		}
		flixel.tweens.FlxTween.tween(FlxG.camera, {zoom: 1.08}, 0.8, {ease: flixel.tweens.FlxEase.quadIn});
		new flixel.util.FlxTimer().start(0.85, function(_) onDone());
	}

	// TAB: busca com lista de resultados (nome da música ou do mod)
	var results:Array<Int> = [];
	var resultIndex:Int = 0;

	function searchBox(x:Float, y:Float, width:Int, height:Int, color:Int, alpha:Float = 1):FlxSprite
	{
		var box:FlxSprite = new FlxSprite(x, y).makeGraphic(width, height, color);
		box.alpha = alpha;
		box.scrollFactor.set();
		searchParts.push(box);
		add(box);
		return box;
	}

	function searchLabel(x:Float, y:Float, width:Float, size:Int, color:Int, align:flixel.text.FlxTextAlign):FlxText
	{
		var label:FlxText = new FlxText(x, y, width, '', size);
		label.setFormat(Paths.font('vcr.ttf'), size, color, align);
		label.scrollFactor.set();
		searchParts.push(label);
		add(label);
		return label;
	}

	function buildSearch()
	{
		// painel de busca — visual fan-made (roxo + ciano)
		searchBox(0, 0, FlxG.width, FlxG.height, 0xFF05040A, 0.72); // fundo
		searchBox(248, 58, 784, 604, 0xFF5B8CFF); // borda externa
		searchBox(252, 62, 776, 596, 0xFF12101C); // corpo
		searchBox(252, 62, 776, 64, 0xFF1C1830); // header
		searchLabel(276, 78, 420, 32, 0xFFFFFFFF, LEFT).text = Language.getPhrase('search_title', 'SEARCH SONGS');
		searchCount = searchLabel(700, 84, 300, 22, 0xFF8EC5FF, RIGHT);

		searchBox(276, 140, 728, 52, 0xFF0E0C18); // campo de texto
		searchBox(276, 140, 728, 2, 0xFF5B8CFF, 0.9); // linha superior do campo
		searchText = searchLabel(292, 152, 700, 28, 0xFFE8F0FF, LEFT);

		searchHighlight = searchBox(276, 206, 728, 44, 0xFF2A4A8A);
		for (i in 0...SEARCH_ROWS)
		{
			searchRows.push(searchLabel(292, 216 + i * 46, 470, 24, 0xFFFFFFFF, LEFT));
			searchMods.push(searchLabel(780, 219 + i * 46, 210, 18, 0xFF8EC5FF, RIGHT));
		}
		searchLabel(252, 620, 776, 18, 0xFF7A90B8, CENTER).text = Language.getPhrase('search_help', 'UP / DOWN: choose     ENTER: go     ESC: close');
		FlxG.stage.addEventListener(openfl.events.KeyboardEvent.KEY_DOWN, onSearchKey);
	}

	function openSearch()
	{
		searching = true;
		query = '';
		if(searchText == null) buildSearch();
		for (part in searchParts) part.visible = true;
		updateResults();
	}

	function closeSearch()
	{
		searching = false;
		searchCooldown = 2;
		for (part in searchParts) part.visible = false;
	}

	// ignora maiúsculas, espaços, hífens e acentos
	function simplify(text:String):String
	{
		var result:String = text.toLowerCase();
		var accents:Array<String> = ['á', 'à', 'â', 'ã', 'é', 'ê', 'í', 'ó', 'ô', 'õ', 'ú', 'ç'];
		var plain:Array<String> = ['a', 'a', 'a', 'a', 'e', 'e', 'i', 'o', 'o', 'o', 'u', 'c'];
		for (i => letter in accents)
			result = StringTools.replace(result, letter, plain[i]);
		for (symbol in [' ', '-', '_', "'", '.'])
			result = StringTools.replace(result, symbol, '');
		return result;
	}

	function updateResults()
	{
		var wanted:String = simplify(query);
		var first:Array<Int> = [];
		var others:Array<Int> = [];
		for (i => song in songs)
		{
			var name:String = simplify(song.songName);
			if(name.indexOf(wanted) == 0) first.push(i); // começa com o texto: vem antes
			else if(name.indexOf(wanted) > 0 || (song.folder != null && simplify(song.folder).indexOf(wanted) >= 0)) others.push(i);
		}
		results = first.concat(others);
		resultIndex = 0;
		drawResults();
	}

	function shorten(text:String, max:Int):String
		return text.length > max ? text.substr(0, max - 3) + '...' : text;

	function drawResults()
	{
		searchText.text = query.length > 0 ? shorten(query, 38) + '_' : Language.getPhrase('search_placeholder', 'Type a song or mod name...');
		searchCount.text = Language.getPhrase('search_count', 'Songs: {1}', [results.length]);

		var start:Int = Std.int(Math.max(0, Math.min(resultIndex - 3, results.length - SEARCH_ROWS)));
		for (row in 0...SEARCH_ROWS)
		{
			var n:Int = start + row;
			var name:String = '';
			var mod:String = '';
			if(n < results.length)
			{
				var song = songs[results[n]];
				name = shorten(song.songName, 30);
				if(song.folder != null) mod = shorten(song.folder, 18);
			}
			else if(row == 0) name = Language.getPhrase('search_none', 'Nothing found :(');

			searchRows[row].text = name;
			searchMods[row].text = mod;
		}

		searchHighlight.visible = results.length > 0;
		searchHighlight.y = 208 + (resultIndex - start) * 46;
	}

	function onSearchKey(event:openfl.events.KeyboardEvent)
	{
		if(!searching || subState != null) return;

		switch(event.keyCode)
		{
			case 13: // Enter
				if(results.length > 0)
				{
					lerpSelected = results[resultIndex];
					changeSelection(results[resultIndex] - curSelected, false);
				}
				closeSearch();
				return;
			case 27 | 9: // Esc, Tab
				closeSearch();
				return;
			case 38 | 40:
				if(results.length > 0) resultIndex = FlxMath.wrap(resultIndex + (event.keyCode == 40 ? 1 : -1), 0, results.length - 1);
				drawResults();
			case 8:
				query = query.substr(0, query.length - 1);
				updateResults();
			default:
				if(event.charCode < 32 || event.charCode == 127) return;
				query += String.fromCharCode(event.charCode);
				updateResults();
		}
	}

	function getVocalFromCharacter(char:String)
	{
		try
		{
			var path:String = Paths.getPath('characters/$char.json', TEXT);
			#if MODS_ALLOWED
			var character:Dynamic = Json.parse(File.getContent(path));
			#else
			var character:Dynamic = Json.parse(Assets.getText(path));
			#end
			return character.vocals_file;
		}
		catch (e:Dynamic) {}
		return null;
	}

	public static function destroyFreeplayVocals() {
		if(vocals != null) vocals.stop();
		vocals = FlxDestroyUtil.destroy(vocals);

		if(opponentVocals != null) opponentVocals.stop();
		opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
	}

	// mod que tem a versão Erect da música escolhida (ou null)
	var erectCache:Map<String, String> = [];

	function erectMod(file:String = 'erect'):String
	{
		#if MODS_ALLOWED
		var name:String = Paths.formatToSongPath(songs[curSelected].songName) + '-erect';
		var key:String = name + '|' + file + '|' + songs[curSelected].folder;
		if(erectCache.exists(key)) return erectCache.get(key);
		erectCache.set(key, null);
		for (mod in [songs[curSelected].folder].concat(Mods.getGlobalMods()))
			if(mod != null && mod != '' && sys.FileSystem.exists(Paths.mods('$mod/data/$name/$name-$file.json')))
			{
				erectCache.set(key, mod);
				return mod;
			}
		#end
		return null;
	}

	function addErectDifficulties()
	{
		if(erectMod() == null) return;
		var list:Array<String> = Difficulty.list.copy();
		if(list.indexOf('Erect') < 0) list.push('Erect');
		if(list.indexOf('Nightmare') < 0 && erectMod('nightmare') != null) list.push('Nightmare');
		Difficulty.list = list;
	}

	function isErect():Bool
	{
		var diff:String = Difficulty.list[curDifficulty];
		return (diff == 'Erect' || diff == 'Nightmare') && erectMod(diff.toLowerCase()) != null;
	}

	// pasta do chart e do áudio para a dificuldade escolhida
	function chartFolder():String
	{
		var name:String = Paths.formatToSongPath(songs[curSelected].songName);
		if(!isErect()) return name;
		Mods.currentModDirectory = erectMod(Difficulty.list[curDifficulty].toLowerCase());
		return name + '-erect';
	}

	function changeDiff(change:Int = 0)
	{
		if (player.playingMusic)
			return;

		curDifficulty = FlxMath.wrap(curDifficulty + change, 0, Difficulty.list.length-1);
		#if !switch
		var scoreName:String = songs[curSelected].songName;
		if(isErect()) scoreName = Paths.formatToSongPath(scoreName) + '-erect';
		intendedScore = Highscore.getScore(scoreName, curDifficulty);
		intendedRating = Highscore.getRating(scoreName, curDifficulty);
		#end

		lastDifficultyName = Difficulty.getString(curDifficulty, false);
		var displayDiff:String = Difficulty.getString(curDifficulty);
		if (Difficulty.list.length > 1)
			diffText.text = '< ' + displayDiff.toUpperCase() + ' >';
		else
			diffText.text = displayDiff.toUpperCase();

		positionHighscore();
		missingText.visible = false;
		missingTextBG.visible = false;
	}

	function changeSelection(change:Int = 0, playSound:Bool = true)
	{
		if (player.playingMusic)
			return;

		curSelected = FlxMath.wrap(curSelected + change, 0, songs.length-1);
		_updateSongLastDifficulty();
		if(playSound) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

		var newColor:Int = songs[curSelected].color;
		if(newColor != intendedColor)
		{
			intendedColor = newColor;
			FlxTween.cancelTweensOf(bg);
			FlxTween.color(bg, 1, bg.color, intendedColor);
		}

		for (i in _lastVisibles)
		{
			songItems[i].alpha = iconArray[i].alpha = (i == curSelected) ? 1 : 0.6;
		}

		Mods.currentModDirectory = songs[curSelected].folder;
		PlayState.storyWeek = songs[curSelected].week;
		Difficulty.loadFromWeek();
		addErectDifficulties();
		
		var savedDiff:String = songs[curSelected].lastDifficulty;
		var lastDiff:Int = Difficulty.list.indexOf(lastDifficultyName);
		if(savedDiff != null && !Difficulty.list.contains(savedDiff) && Difficulty.list.contains(savedDiff))
			curDifficulty = Math.round(Math.max(0, Difficulty.list.indexOf(savedDiff)));
		else if(lastDiff > -1)
			curDifficulty = lastDiff;
		else if(Difficulty.list.contains(Difficulty.getDefault()))
			curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(Difficulty.getDefault())));
		else
			curDifficulty = 0;

		changeDiff();
		_updateSongLastDifficulty();
	}

	inline private function _updateSongLastDifficulty()
		songs[curSelected].lastDifficulty = Difficulty.getString(curDifficulty, false);

	private function positionHighscore()
	{
		scoreText.x = FlxG.width - scoreText.width - 6;
		scoreBG.scale.x = FlxG.width - scoreText.x + 6;
		scoreBG.x = FlxG.width - (scoreBG.scale.x / 2);
		diffText.x = Std.int(scoreBG.x + (scoreBG.width / 2));
		diffText.x -= diffText.width / 2;
	}

	var _drawDistance:Int = 4;
	var _lastVisibles:Array<Int> = [];
	function createSongItem(i:Int)
	{
		var lastDirectory:String = Mods.currentModDirectory;
		Mods.currentModDirectory = songs[i].folder;

		var songText:Alphabet = new Alphabet(190, 320, songs[i].songName, true);
		songText.targetY = i;
		songText.scaleX = Math.min(1, 880 / songText.width);
		songText.snapToPosition();
		songText.isMenuItem = false;
		grpSongs.add(songText);
		songItems[i] = songText;

		var icon:HealthIcon = new HealthIcon(songs[i].songCharacter);
		icon.sprTracker = songText;
		grpIcons.add(icon);
		iconArray[i] = icon;

		Mods.currentModDirectory = lastDirectory;
	}

	var infoText:FlxText;

	function showLastResult()
	{
		if(PlayState.lastResult == null) return;
		var panel:FlxText = new FlxText(FlxG.width - 340, 130, 300, PlayState.lastResult, 22);
		panel.setFormat(Paths.font('vcr.ttf'), 22, FlxColor.WHITE, RIGHT, OUTLINE, FlxColor.BLACK);
		panel.scrollFactor.set();
		add(panel);
		PlayState.lastResult = null;

		panel.x += 360;
		FlxTween.tween(panel, {x: panel.x - 360}, 0.5, {ease: flixel.tweens.FlxEase.backOut});
		FlxTween.tween(panel, {alpha: 0}, 0.6, {startDelay: 6});
	}

	// F3: lista dos replays salvos da música escolhida
	var replayList:Array<String> = null;
	var replayIndex:Int = 0;
	var replayPanel:FlxText;
	var replayChosen:Bool = false;

	function replayBase():String
	{
		var previous:String = Mods.currentModDirectory;
		Mods.currentModDirectory = songs[curSelected].folder;
		var file:String = backend.Replay.path(Paths.formatToSongPath(songs[curSelected].songName) + (isErect() ? '-erect' : ''), curDifficulty,
			(Std.int(ClientPrefs.getGameplaySetting('mania')) == 0 ? 4 : Std.int(ClientPrefs.getGameplaySetting('mania'))), ClientPrefs.getGameplaySetting('opponentplay') == true);
		Mods.currentModDirectory = previous;
		return file;
	}

	// devolve true enquanto a lista estiver aberta
	function updateReplayList():Bool
	{
		replayChosen = false;
		if(replayList == null)
		{
			if(!FlxG.keys.justPressed.F3 || player.playingMusic) return false;
			var found:Array<String> = backend.Replay.list(replayBase());
			if(found.length == 0) return false;
			replayList = found;
			replayIndex = 0;
			if(replayPanel == null)
			{
				replayPanel = new FlxText(240, 110, 800, '', 26);
				replayPanel.setFormat(Paths.font('vcr.ttf'), 26, FlxColor.WHITE, CENTER);
				replayPanel.setBorderStyle(OUTLINE, FlxColor.BLACK, 4);
				replayPanel.scrollFactor.set();
				add(replayPanel);
			}
			replayPanel.visible = true;
			drawReplayList();
			return true;
		}

		if(controls.BACK)
		{
			replayList = null;
			replayPanel.visible = false;
		}
		else if(controls.ACCEPT)
		{
			PlayState.watchFile = replayList[replayIndex];
			replayList = null;
			replayPanel.visible = false;
			replayChosen = true;
			return false; // segue para começar a música
		}
		else if(controls.UI_UP_P || controls.UI_DOWN_P)
		{
			replayIndex = FlxMath.wrap(replayIndex + (controls.UI_DOWN_P ? 1 : -1), 0, replayList.length - 1);
			drawReplayList();
		}
		return true;
	}

	function drawReplayList()
	{
		var text:String = 'REPLAYS (' + replayList.length + ')\n\n';
		var start:Int = Std.int(Math.max(0, replayIndex - 5));
		for (i in start...Std.int(Math.min(replayList.length, start + 11)))
			text += (i == replayIndex ? '> ' : '  ') + backend.Replay.describe(replayList[i]) + '\n';
		replayPanel.text = text;
	}

	// existe replay desta música, dificuldade e modo?
	function hasReplay():Bool
	{
		#if sys
		var previous:String = Mods.currentModDirectory;
		Mods.currentModDirectory = songs[curSelected].folder;
		var file:String = backend.Replay.path(Paths.formatToSongPath(songs[curSelected].songName) + (isErect() ? '-erect' : ''), curDifficulty,
			(Std.int(ClientPrefs.getGameplaySetting('mania')) == 0 ? 4 : Std.int(ClientPrefs.getGameplaySetting('mania'))), ClientPrefs.getGameplaySetting('opponentplay') == true);
		Mods.currentModDirectory = previous;
		return backend.Replay.list(file).length > 0;
		#else
		return false;
		#end
	}
	var infoKey:String = '';
	var infoWait:Float = 0;
	var infoPending:Bool = false;

	// F: favorita, Q/E: filtro; devolve true se a lista for recarregar
	function updateLibrary(elapsed:Float):Bool
	{
		if(infoText == null || player.playingMusic || songs.length == 0) return false;
		var song:SongMetadata = songs[curSelected];

		if(FlxG.keys.justPressed.F)
		{
			backend.FreeplayLibrary.toggleFavorite(song);
			if(backend.FreeplayLibrary.isFavorite(song)) popTime = 0;
			else breakHeart();
			FlxG.sound.play(Paths.sound('confirmMenu'), 0.5);
			infoKey = '';
		}
		if(FlxG.keys.justPressed.Q || FlxG.keys.justPressed.E)
		{
			backend.FreeplayLibrary.nextFilter(FlxG.keys.justPressed.E ? 1 : -1);
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
			curSelected = 0;
			persistentUpdate = false;
			MusicBeatState.resetState();
			return true;
		}

		var key:String = '$curSelected|$curDifficulty';
		if(key != infoKey)
		{
			infoKey = key;
			infoWait = 0.3; // só lê o chart quando a seleção para
			infoPending = true;
			infoText.text = '';
		}
		else if(infoWait > 0)
		{
			infoWait -= elapsed;
			#if DISCORD_ALLOWED
			if(infoWait <= 0) DiscordClient.changePresence('No Freeplay', 'Olhando: ' + song.songName, song.songCharacter);
			#end
		}
		else if(infoPending)
		{
			var details:String = backend.FreeplayLibrary.info(song, curDifficulty);
			if(details != null)
			{
				infoPending = false;
				showInfo(song, details);
			}
		}
		return false;
	}

	function showInfo(song:SongMetadata, details:String)
	{
		var best:Float = Highscore.getRating(Paths.formatToSongPath(song.songName) + (isErect() ? '-erect' : ''), curDifficulty);
		if(best > 0) details += '   ' + Language.getPhrase('lib_best', 'BEST') + ': ${CoolUtil.floorDecimal(best * 100, 2)}%';

		infoText.text = details + (backend.FreeplayLibrary.isFavorite(song) ? '   * ' + Language.getPhrase('lib_favorite', 'FAVORITE') : '')
			+ '\n' + (hasReplay() ? Language.getPhrase('replay_watch', 'F3: WATCH REPLAY') : Language.getPhrase('replay_none', 'No replay yet: finish the song once'))
			+ '\nF4: ' + Language.getPhrase('lib_random', 'RANDOM') + '   F: ' + Language.getPhrase('lib_favorite', 'FAVORITE') + '   Q/E: FILTRO';
	}

	// corações das favoritas (um pequeno grupo reaproveitado)
	var hearts:Array<FlxSprite> = [];
	var popTime:Float = 1;
	static inline var HEART_SCALE:Float = 0.6;

	function newHeart():FlxSprite
	{
		var heart:FlxSprite = new FlxSprite();
		heart.frames = Paths.getSparrowAtlas('freeplay/Favorite');
		heart.animation.addByPrefix('idle', 'Favorite', 6, true);
		heart.animation.play('idle');
		heart.scale.set(HEART_SCALE, HEART_SCALE);
		heart.updateHitbox();
		heart.antialiasing = ClientPrefs.data.antialiasing;
		heart.scrollFactor.set();
		return heart;
	}

	function createHearts()
	{
		hearts = [];
		for (i in 0...10)
		{
			var heart:FlxSprite = newHeart();
			heart.visible = false;
			hearts.push(heart);
			add(heart);
		}
	}

	function updateHearts(elapsed:Float)
	{
		popTime = Math.min(1, popTime + elapsed * 4);
		var used:Int = 0;
		for (i in _lastVisibles)
		{
			if(used >= hearts.length || !backend.FreeplayLibrary.isFavorite(songs[i])) continue;
			var item:Alphabet = songItems[i];
			var heart:FlxSprite = hearts[used++];
			heart.visible = true;
			heart.alpha = item.alpha;
			heart.setPosition(item.x - heart.width + 10, item.y + item.height / 2 - heart.height / 2);
			// ao favoritar, o coração cresce e volta
			var size:Float = HEART_SCALE * (i == curSelected ? 1 + Math.sin(popTime * Math.PI) * 0.8 : 1);
			heart.scale.set(size, size);
		}
		for (n in used...hearts.length) hearts[n].visible = false;
	}

	// ao desfavoritar, uma cópia do coração sai voando
	function breakHeart()
	{
		var item:Alphabet = songItems[curSelected];
		if(item == null) return;
		var heart:FlxSprite = newHeart();
		heart.setPosition(item.x - heart.width + 10, item.y + item.height / 2 - heart.height / 2);
		add(heart);
		FlxTween.tween(heart, {x: heart.x - 80, y: heart.y - 140, angle: -50, alpha: 0}, 0.7,
			{ease: flixel.tweens.FlxEase.backIn, onComplete: function(_) {
				remove(heart, true);
				heart.destroy();
			}});
	}

	var selectedTime:Float = 0;
	var animatedSong:Int = -1;
	var listKick:Float = 0;
	var cleanedAt:Int = -1;

	public function updateTexts(elapsed:Float = 0.0)
	{
		lerpSelected = FlxMath.lerp(curSelected, lerpSelected, Math.exp(-elapsed * 9.6));
		for (i in _lastVisibles)
		{
			songItems[i].visible = songItems[i].active = false;
			iconArray[i].visible = iconArray[i].active = false;
		}
		_lastVisibles.resize(0); // reaproveita a lista, sem criar outra a cada quadro

		// saltos grandes (Home/End) não passam por todas as músicas do meio
		if(Math.abs(curSelected - lerpSelected) > 6)
			lerpSelected = curSelected + (lerpSelected < curSelected ? -6 : 6);

		listKick = FlxMath.lerp(0, listKick, Math.exp(-elapsed * 14));
		if(animatedSong != curSelected)
		{
			if(animatedSong >= 0) listKick = curSelected > animatedSong ? 34 : -34;
			animatedSong = curSelected;
			selectedTime = 0;
		}
		selectedTime += elapsed;

		var min:Int = Math.round(Math.max(0, Math.min(songs.length, lerpSelected - _drawDistance)));
		var max:Int = Math.round(Math.max(0, Math.min(songs.length, lerpSelected + _drawDistance)));
		for (i in min...max)
		{
			if (songItems[i] == null) createSongItem(i);
			var item:Alphabet = songItems[i];
			item.visible = item.active = true;
			item.x = ((item.targetY - lerpSelected) * item.distancePerItem.x) + item.startPosition.x;
			item.y = ((item.targetY - lerpSelected) * 1.3 * item.distancePerItem.y) + item.startPosition.y;

			var icon:HealthIcon = iconArray[i];
			icon.visible = icon.active = true;
			item.alpha = icon.alpha = (i == curSelected) ? 1 : 0.6;

			item.y += listKick; // a lista dá um empurrão na direção da seta

			// a música escolhida desliza para a direita e o ícone pulsa
			var pulse:Float = 1;
			if(i == curSelected)
			{
				var slide:Float = Math.min(1, selectedTime * 5);
				item.x += 45 * slide * (2 - slide);
				pulse = 1.12 + 0.1 * Math.abs(Math.sin(selectedTime * 5));
			}
			icon.scale.set(pulse, pulse);
			_lastVisibles.push(i);
		}
		updateHearts(elapsed);

		// deixa os vizinhos prontos aos poucos, para não criar tudo na hora de rolar
		for (step in 1...21)
		{
			var near:Int = curSelected + (step % 2 == 0 ? -(step >> 1) : (step + 1) >> 1);
			if(near < 0 || near >= songs.length || songItems[near] != null) continue;
			createSongItem(near);
			songItems[near].visible = songItems[near].active = false;
			iconArray[near].visible = iconArray[near].active = false;
			break;
		}

		// libera textos e ícones que ficaram longe (menos objetos na memória)
		if(cleanedAt == curSelected) return; // só limpa quando a seleção muda
		cleanedAt = curSelected;
		for (i in grpSongs.members.copy())
		{
			var index:Int = i.targetY;
			if(Math.abs(index - curSelected) <= 30 || _lastVisibles.contains(index)) continue;
			var icon:HealthIcon = iconArray[index];
			grpIcons.remove(icon, true);
			icon.destroy();
			iconArray[index] = null;
			grpSongs.remove(i, true);
			i.destroy();
			songItems[index] = null;
		}
	}

	override function destroy():Void
	{
		FlxG.mouse.visible = false;
		FlxG.stage.removeEventListener(openfl.events.KeyboardEvent.KEY_DOWN, onSearchKey);
		super.destroy();

		FlxG.autoPause = ClientPrefs.data.autoPause;
		if (!FlxG.sound.music.playing && !stopMusicPlay)
			FlxG.sound.playMusic(Paths.music('freakyMenu'));
	}	
}

class SongMetadata
{
	public var songName:String = "";
	public var week:Int = 0;
	public var songCharacter:String = "";
	public var color:Int = -7179779;
	public var folder:String = "";
	public var lastDifficulty:String = null;

	public function new(song:String, week:Int, songCharacter:String, color:Int)
	{
		this.songName = song;
		this.week = week;
		this.songCharacter = songCharacter;
		this.color = color;
		this.folder = Mods.currentModDirectory;
		if(this.folder == null) this.folder = '';
	}
}