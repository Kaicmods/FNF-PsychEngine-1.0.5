package states.editors;

import backend.StageData;
import backend.PsychCamera;
import objects.Character;
import psychlua.LuaUtils;

import flixel.FlxObject;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.math.FlxRect;
import flixel.util.FlxDestroyUtil;

import openfl.utils.Assets;

import openfl.display.Sprite;

import openfl.net.FileReference;

import openfl.events.Event;
import openfl.events.IOErrorEvent;

import psychlua.ModchartSprite;
import flash.net.FileFilter;

import states.editors.content.Prompt;
import states.editors.content.PreloadListSubState;
import states.editors.content.StageScript;
import states.editors.content.StageAssetBrowser;

class StageEditorState extends MusicBeatState implements PsychUIEventHandler.PsychUIEvent
{
	final minZoom = 0.1;
	final maxZoom = 2;

	var gf:Character;
	var dad:Character;
	var boyfriend:Character;
	var stageJson:StageFile;

	var camGame:FlxCamera;
	public var camHUD:FlxCamera;

	var UI_stagebox:PsychUIBox;
	var UI_box:PsychUIBox;
	var spriteList_box:PsychUIBox;
	var stageSprites:Array<StageEditorMetaSprite> = [];
	public function new(stageToLoad:String = 'stage', cachedJson:StageFile = null)
	{
		lastLoadedStage = stageToLoad;
		stageJson = cachedJson;
		super();
	}

	var lastLoadedStage:String;
	var camFollow:FlxObject = new FlxObject(0, 0, 1, 1);

	var helpBg:FlxSprite;
	var helpTexts:FlxSpriteGroup;
	var posTxt:FlxText;
	var outputTxt:FlxText;

	var animationEditor:StageEditorAnimationSubstate;
	var unsavedProgress:Bool = false;
	
	var selectionSprites:FlxSpriteGroup = new FlxSpriteGroup();
	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		camGame = initPsychCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		FlxG.cameras.add(camHUD, false);

		#if DISCORD_ALLOWED
		DiscordClient.changePresence('Editando um cenário', 'Stage: ' + lastLoadedStage);
		#end

		if(stageJson == null) stageJson = StageData.getStageFile(lastLoadedStage);
		FlxG.camera.follow(null, LOCKON, 0);

		loadJsonAssetDirectory();
		gf = new Character(0, 0, stageJson._editorMeta != null ? stageJson._editorMeta.gf : 'gf');
		gf.visible = !(stageJson.hide_girlfriend);
		gf.scrollFactor.set(0.95, 0.95);
		dad = new Character(0, 0, stageJson._editorMeta != null ? stageJson._editorMeta.dad : 'dad');
		boyfriend = new Character(0, 0, stageJson._editorMeta != null ? stageJson._editorMeta.boyfriend : 'bf', true);

		for (i in 0...4)
		{
			var spr:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.LIME);
			spr.alpha = 0.8;
			selectionSprites.add(spr);
		}

		FlxG.camera.zoom = stageJson.defaultZoom;
		repositionGirlfriend();
		repositionDad();
		repositionBoyfriend();
		var point = focusOnTarget('boyfriend');
		FlxG.camera.scroll.set(point.x - FlxG.width/2, point.y - FlxG.height/2);

		screenUI();
		spriteCreatePopup();
		editorUI();
		
		add(camFollow);
		grid = new FlxBackdrop(FlxGridOverlay.createGrid(50, 50, 100, 100, true, 0x22FFFFFF, 0x00000000));
		grid.visible = false;
		add(grid);
		updateSpriteList();
		buildTools();
		buildCams();

		addHelpScreen();
		FlxG.mouse.visible = true;
		animationEditor = new StageEditorAnimationSubstate();

		super.create();
	}

	function loadJsonAssetDirectory()
	{
		var directory:String = 'shared';
		var weekDir:String = stageJson.directory;
		if (weekDir != null && weekDir.length > 0 && weekDir != '') directory = weekDir;

		Paths.setCurrentLevel(directory);
		trace('Setting asset folder to ' + directory);
	}

	var showSelectionQuad:Bool = true;
	function addHelpScreen()
	{
		#if FLX_DEBUG
		var btn = 'F3';
		#else
		var btn = 'F2';
		#end

		var str:Array<String> = ["E/Q ou roda do mouse - Zoom",
			"J/K/L/I ou botão do meio - Mover a câmera, R - Resetar zoom",
			"Setas, arrastar ou botão direito - Mover objeto (Alt: grade de 10)",
			"Shift - 4x mais rápido, Ctrl - Precisão",
			"Ctrl+Z/Y - Desfazer/Refazer, Ctrl+S - Salvar",
			"Ctrl+C/V - Copiar/Colar posição, Ctrl+D - Duplicar",
			"Vírgula/Ponto - Girar, N/M - Escala",
			"[ ] - Transparência, X/Y - Espelhar",
			"PageUp/Down - Camada, B - Bloquear, V - Esconder",
			"F - Focar objeto, G - Grade, T - Ferramentas",
			"Shift+Clique - Marcar grupo",
			"H - Quadrados das câmeras (arraste), 1/2/3 - BF/Dad/GF",
			'$btn - Esconder painéis, F12 - Contorno da seleção'
		];

		helpBg = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		helpBg.scale.set(FlxG.width, FlxG.height);
		helpBg.updateHitbox();
		helpBg.alpha = 0.6;
		helpBg.cameras = [camHUD];
		helpBg.active = helpBg.visible = false;
		add(helpBg);

		helpTexts = new FlxSpriteGroup();
		helpTexts.cameras = [camHUD];
		for (i => txt in str)
		{
			if(txt.length < 1) continue;

			var helpText:FlxText = new FlxText(0, 0, 680, txt, 16);
			helpText.setFormat(null, 16, FlxColor.WHITE, CENTER, OUTLINE_FAST, FlxColor.BLACK);
			helpText.borderColor = FlxColor.BLACK;
			helpText.scrollFactor.set();
			helpText.borderSize = 1;
			helpText.screenCenter();
			add(helpText);
			helpText.y += ((i - str.length/2) * 32) + 16;
			helpText.active = false;
			helpTexts.add(helpText);
		}
		helpTexts.active = helpTexts.visible = false;
		add(helpTexts);
	}

	function updateSpriteList()
	{
		for (spr in stageSprites)
			if(spr != null && !StageData.reservedNames.contains(spr.type))
				spr.sprite = FlxDestroyUtil.destroy(spr.sprite);

		stageSprites = [];
		var list:Map<String, FlxSprite> = [];
		if(stageJson.objects != null && stageJson.objects.length > 0)
		{
			list = StageData.addObjectsToState(stageJson.objects, gf, dad, boyfriend, null, true);
			for (key => spr in list)
				stageSprites[spr.ID] = new StageEditorMetaSprite(stageJson.objects[spr.ID], spr);

			/*for (num => spr in stageSprites)
				trace('$num: ${spr.type}, ${spr.name}');*/
		}

		for (character in ['gf', 'dad', 'boyfriend'])
			if(!list.exists(character))
				stageSprites.push(new StageEditorMetaSprite({type: character}, Reflect.field(this, character)));

		updateSpriteListRadio();
	}

	var spriteListRadioGroup:PsychUIRadioGroup;
	var duplicateSelected:Void->Void;

	var dragging:StageEditorMetaSprite = null;
	var dragMouseX:Float = 0;
	var dragMouseY:Float = 0;
	var dragStartX:Float = 0;
	var dragStartY:Float = 0;
	var history:Array<String> = [];
	var future:Array<String> = [];
	var lastState:String = null;
	var historyTime:Float = 0;
	var locked:Array<StageEditorMetaSprite> = [];
	var posClipboard:Array<Float> = null;
	var grid:FlxBackdrop;

	var toolBox:PsychUIBox;
	var marked:Array<StageEditorMetaSprite> = [];
	var gameFrame:FlxSprite;
	var night:FlxSprite;
	var dancing:Bool = false;
	var bpm:Float = 120;
	var beatTime:Float = 0;
	var touring:Bool = false;
	var tourTime:Float = 0;
	var tourBase:Float = 0;
	var autoBackup:Bool = false;
	var backupTime:Float = 0;

	function isChar(m:StageEditorMetaSprite) return StageData.reservedNames.contains(m.type);
	function usable(m:StageEditorMetaSprite) return stageSprites.contains(m) && !locked.contains(m);

	function place(m:StageEditorMetaSprite, x:Float, y:Float)
	{
		m.x = Math.round(x);
		m.y = Math.round(y);
		var pos:Array<Dynamic> = switch(m.type)
		{
			case 'boyfriend': stageJson.boyfriend;
			case 'gf': stageJson.girlfriend;
			case 'dad': stageJson.opponent;
			default: null;
		}
		if(pos != null)
		{
			var char:Character = cast m.sprite;
			pos[0] = m.x - char.positionArray[0];
			pos[1] = m.y - char.positionArray[1];
		}
		unsavedProgress = true;
	}

	function reorder(m:StageEditorMetaSprite, index:Int)
	{
		stageSprites.remove(m);
		stageSprites.insert(index, m);
		updateSpriteListRadio(); // updateSpriteList() would reload and discard edits
		selectMeta(m);
		unsavedProgress = true;
	}

	function act(f:StageEditorMetaSprite->Void, chars:Bool = false):Void->Void
		return function()
		{
			var m = currentMeta();
			if(m == null || locked.contains(m) || (!chars && isChar(m))) return showOutput('Selecione um objeto válido', true);
			
			f(m);
			updateSelectedUI();
		};

	function each(f:StageEditorMetaSprite->Void)
		for (m in marked) if(usable(m)) { f(m); }

	function toggleMark(m:StageEditorMetaSprite)
	{
		if(!marked.remove(m)) marked.push(m);
		showOutput('Marcados: ${marked.length}');
	}

	function focusCam(target:String)
	{
		var p = focusOnTarget(target);
		FlxG.camera.target = null;
		FlxG.camera.zoom = stageJson.defaultZoom;
		FlxG.camera.scroll.set(p.x - FlxG.width/2, p.y - FlxG.height/2);
	}

	function jsonText():String
	{
		saveObjectsToJson();
		return haxe.Json.stringify(stageJson, '\t');
	}

	function backup()
	{
		#if sys
		try
		{
			sys.io.File.saveContent('backup_$lastLoadedStage.json', jsonText());
			showOutput('Backup salvo');
		}
		catch(e:Dynamic) showOutput('Falha no backup: $e', true);
		#else
		showOutput('Backup indisponível aqui', true);
		#end
	}

	function addTools(tab:String, list:Array<{n:String, f:Void->Void}>)
	{
		var menu = toolBox.getTab(tab).menu;
		for (i => b in list)
			menu.add(new PsychUIButton(10 + (i % 3) * 90, 10 + Std.int(i / 3) * 28, b.n, b.f, 80));
	}

	function buildTools()
	{
		night = new FlxSprite().makeGraphic(1, 1, 0xFF101048);
		night.scale.set(FlxG.width * 12, FlxG.height * 12);
		night.screenCenter();
		night.scrollFactor.set();
		night.alpha = 0.45;
		night.visible = false;
		add(night);

		// moldura da tela do jogo + regra dos terços
		var w = FlxG.width, h = FlxG.height;
		var bmp = new openfl.display.BitmapData(w, h, true, 0xFFFFFF00);
		bmp.fillRect(new openfl.geom.Rectangle(4, 4, w - 8, h - 8), 0);
		for (i in 1...3)
		{
			bmp.fillRect(new openfl.geom.Rectangle(w * i / 3, 0, 1, h), 0x88FFFFFF);
			bmp.fillRect(new openfl.geom.Rectangle(0, h * i / 3, w, 1), 0x88FFFFFF);
		}
		gameFrame = new FlxSprite().loadGraphic(bmp);
		gameFrame.cameras = [camHUD];
		gameFrame.visible = false;
		add(gameFrame);

		toolBox = new PsychUIBox(25, FlxG.height - 200, 290, 160, ['Objeto', 'Grupo', 'Vista', 'Arquivo', 'Câmera']);
		toolBox.cameras = [camHUD];
		add(toolBox);

		addTools('Objeto', [
			{n: 'Centrar X', f: act(m -> place(m, centerX(m), m.y), true)},
			{n: 'Centrar Y', f: act(m -> place(m, m.x, centerY(m)), true)},
			{n: 'Cobrir tela', f: act(m -> {
				var k = Math.max(FlxG.width / stageJson.defaultZoom / m.sprite.width, FlxG.height / stageJson.defaultZoom / m.sprite.height);
				m.setScale(m.scale[0] * k, m.scale[1] * k);
				place(m, centerX(m), centerY(m));
			})},
			{n: 'Resetar', f: act(m -> { m.setScale(1, 1); m.angle = 0; m.alpha = 1; m.flipX = m.flipY = false; })},
			{n: 'Cópia espelho', f: act(m -> {
				duplicateSelected();
				var c = currentMeta();
				c.flipX = !m.flipX;
				place(c, m.x + m.sprite.width, m.y);
			})},
			{n: 'Repetir x3', f: act(m -> for (i in 1...4) { duplicateSelected(); place(currentMeta(), m.x + m.sprite.width * i, m.y); })},
			{n: 'Pra frente', f: act(m -> reorder(m, stageSprites.length - 1), true)},
			{n: 'Pro fundo', f: act(m -> reorder(m, 0), true)},
			{n: 'Suavização', f: act(m -> { m.antialiasing = !m.antialiasing; unsavedProgress = true; })},
			{n: 'Parallax +', f: act(m -> { m.setScrollFactor(m.scroll[0] + 0.05, m.scroll[1] + 0.05); unsavedProgress = true; })},
			{n: 'Parallax -', f: act(m -> { m.setScrollFactor(m.scroll[0] - 0.05, m.scroll[1] - 0.05); unsavedProgress = true; })}
		]);

		addTools('Grupo', [
			{n: 'Marcar', f: () -> if(currentMeta() != null) toggleMark(currentMeta())},
			{n: 'Marcar tudo', f: () -> { marked = stageSprites.copy(); showOutput('Marcados: ${marked.length}'); }},
			{n: 'Limpar', f: () -> marked = []},
			{n: 'Alinhar X', f: act(m -> each(o -> place(o, m.x, o.y)), true)},
			{n: 'Alinhar base', f: act(m -> each(o -> place(o, o.x, m.y + m.sprite.height - o.sprite.height)), true)},
			{n: 'Distribuir X', f: () -> {
				var list = marked.filter(usable);
				if(list.length < 3) return showOutput('Marque 3 ou mais', true);
				list.sort((a, b) -> Std.int(a.x - b.x));
				var first = list[0].x;
				var gap = (list[list.length - 1].x - first) / (list.length - 1);
				for (i => m in list) { place(m, first + gap * i, m.y); }
			}},
			{n: 'Solo', f: act(m -> for (o in stageSprites) o.visible = (o == m), true)},
			{n: 'Mostrar tudo', f: () -> { for (o in stageSprites) o.visible = true; gf.visible = !stageJson.hide_girlfriend; }},
			{n: 'Liberar tudo', f: () -> locked = []}
		]);

		addTools('Vista', [
			{n: 'Câm. Dad', f: () -> focusCam('dad')},
			{n: 'Câm. GF', f: () -> focusCam('gf')},
			{n: 'Câm. BF', f: () -> focusCam('boyfriend')},
			{n: 'Moldura', f: () -> gameFrame.visible = !gameFrame.visible},
			{n: 'Filtro noite', f: () -> night.visible = !night.visible},
			{n: 'Passeio', f: () -> { touring = !touring; if(touring) { tourTime = 0; tourBase = FlxG.camera.scroll.x; FlxG.camera.target = null; } else FlxG.camera.scroll.x = tourBase; }},
			{n: 'Dançar', f: () -> dancing = !dancing},
			{n: 'BPM -10', f: () -> { bpm = Math.max(40, bpm - 10); showOutput('BPM $bpm'); }},
			{n: 'BPM +10', f: () -> { bpm = Math.min(300, bpm + 10); showOutput('BPM $bpm'); }}
		]);

		addTools('Arquivo', [
			{n: 'Salvar', f: () -> saveData()},
			{n: 'Copiar JSON', f: () -> { lime.system.Clipboard.text = jsonText(); showOutput('JSON copiado'); }},
			{n: 'Backup', f: () -> backup()},
			{n: 'Auto backup', f: () -> { autoBackup = !autoBackup; backupTime = 0; showOutput(autoBackup ? 'Backup a cada 60 s' : 'Auto backup desligado'); }}
		]);
	}

	var camBoxes:Array<FlxSprite> = [];
	var camAreas:Array<FlxSprite> = [];
	var camLabels:Array<FlxText> = [];
	var showCams:Bool = true;
	var showAreas:Bool = false;
	var camAlpha:Float = 0.5;
	var camDrag:Int = -1;
	var camGrabX:Float = 0;
	var camGrabY:Float = 0;

	// 0 = BF, 1 = Dad, 2 = GF
	function camOffset(i:Int):Array<Float>
	{
		var off = switch(i) { case 0: stageJson.camera_boyfriend; case 1: stageJson.camera_opponent; default: stageJson.camera_girlfriend; }
		if(off == null || off.length < 2)
		{
			off = [0, 0];
			switch(i) { case 0: stageJson.camera_boyfriend = off; case 1: stageJson.camera_opponent = off; default: stageJson.camera_girlfriend = off; }
		}
		return off;
	}

	function syncCamSteppers()
	{
		var b = camOffset(0), d = camOffset(1), g = camOffset(2);
		camBfStepperX.value = b[0];
		camBfStepperY.value = b[1];
		camDadStepperX.value = d[0];
		camDadStepperY.value = d[1];
		camGfStepperX.value = g[0];
		camGfStepperY.value = g[1];
	}

	function fadeCams(amount:Float)
	{
		camAlpha = FlxMath.bound(camAlpha + amount, 0.1, 1);
		FlxG.save.data.stageCamAlpha = camAlpha;
		FlxG.save.flush();
		showOutput('Opacidade: ${Math.round(camAlpha * 100)}%');
	}

	// sprites só do editor: não entram no JSON do stage
	function buildCams()
	{
		if(FlxG.save.data.stageCamAlpha != null) camAlpha = FlxG.save.data.stageCamAlpha;
		for (i in 0...3)
		{
			var area = new FlxSprite().makeGraphic(1, 1, FlxColor.RED);
			camAreas.push(area);
			add(area);
		}
		for (name in ['BF', 'DAD', 'GF'])
		{
			var box = new FlxSprite().makeGraphic(1, 1, FlxColor.RED);
			camBoxes.push(box);
			add(box);
			var label = new FlxText(0, 0, 80, name, 14);
			label.setFormat(null, 14, FlxColor.WHITE, CENTER, OUTLINE_FAST, FlxColor.BLACK);
			camLabels.push(label);
			add(label);
		}

		addTools('Câmera', [
			{n: 'Mostrar', f: () -> showCams = !showCams},
			{n: 'Opac. -', f: () -> fadeCams(-0.1)},
			{n: 'Opac. +', f: () -> fadeCams(0.1)},
			{n: 'Área', f: () -> showAreas = !showAreas}
		]);
	}

	function overAnyUI():Bool
		return overTools() || (UI_box.visible && (FlxG.mouse.overlaps(UI_box, camHUD)
			|| FlxG.mouse.overlaps(UI_stagebox, camHUD) || FlxG.mouse.overlaps(spriteList_box, camHUD)));

	function updateCams()
	{
		if(PsychUIInputText.focusOn == null && FlxG.keys.justPressed.H) showCams = !showCams;

		var zoom = FlxG.camera.zoom;
		var mouse = FlxG.mouse.getWorldPosition(camGame);
		var click = FlxG.mouse.justPressed && !helpBg.visible && !createPopup.visible && !overAnyUI();
		var i = 3;
		while(--i >= 0)
		{
			var on = showCams && UI_box.visible && (i != 2 || gf.visible);
			var point = focusOnTarget(['boyfriend', 'dad', 'gf'][i]);
			var px = point.x, py = point.y;

			var box = camBoxes[i];
			box.scale.set(44 / zoom, 44 / zoom);
			box.updateHitbox();
			box.setPosition(px - box.width / 2, py - box.height / 2);
			box.alpha = camAlpha;
			box.visible = on;

			if(click && camDrag < 0 && on && box.overlapsPoint(mouse))
			{
				var off = camOffset(i);
				camDrag = i;
				camGrabX = off[0] - mouse.x;
				camGrabY = off[1] - mouse.y;
			}

			// área que o jogo mostra quando a câmera está neste personagem
			var area = camAreas[i];
			area.scale.set(FlxG.width / stageJson.defaultZoom, FlxG.height / stageJson.defaultZoom);
			area.updateHitbox();
			area.setPosition(px - area.width / 2, py - area.height / 2);
			area.alpha = camAlpha * 0.3;
			area.visible = on && (showAreas || camDrag == i);

			var label = camLabels[i];
			label.scale.set(1 / zoom, 1 / zoom);
			label.setPosition(px - label.width / 2, py - label.height / 2);
			label.visible = on;
		}

		if(camDrag >= 0)
		{
			if(FlxG.mouse.pressed)
			{
				var off = camOffset(camDrag);
				var nx = Math.round(camGrabX + mouse.x), ny = Math.round(camGrabY + mouse.y);
				if(off[0] != nx || off[1] != ny)
				{
					off[0] = nx;
					off[1] = ny;
					unsavedProgress = true;
					syncCamSteppers();
					posTxt.text = 'Câm. X: $nx\nY: $ny';
				}
			}
			else
			{
				camDrag = -1;
				_updateCamera();
			}
		}
		mouse.put();
	}

	function overTools():Bool
		return toolBox.visible && FlxG.mouse.overlaps(toolBox, camHUD);

	function tick(elapsed:Float)
	{
		updateCams();
		if(PsychUIInputText.focusOn == null)
		{
			if(FlxG.keys.justPressed.ONE) focusCam('boyfriend');
			if(FlxG.keys.justPressed.TWO) focusCam('dad');
			if(FlxG.keys.justPressed.THREE) focusCam('gf');
		}
		historyTime += elapsed;
		if(historyTime >= 0.3 && dragging == null && camDrag < 0 && !FlxG.mouse.pressed && !FlxG.mouse.pressedRight)
		{
			historyTime = 0;
			commit();
		}
		if(PsychUIInputText.focusOn == null && FlxG.keys.justPressed.T) toolBox.visible = toolBox.active = !toolBox.visible;
		var k = FlxG.camera.zoom / stageJson.defaultZoom;
		gameFrame.scale.set(k, k);
		if(touring)
		{
			tourTime += elapsed;
			FlxG.camera.scroll.x = tourBase + Math.sin(tourTime) * 300;
		}
		if(dancing && (beatTime += elapsed) >= 60 / bpm)
		{
			beatTime = 0;
			gf.dance();
			dad.dance();
			boyfriend.dance();
			for (m in stageSprites)
				if(!isChar(m) && m.firstAnimation != null && m.sprite.animation.getByName(m.firstAnimation) != null)
					m.sprite.animation.play(m.firstAnimation, true);
		}
		if(autoBackup && (backupTime += elapsed) >= 60)
		{
			backupTime = 0;
			backup();
		}
	}

	function commit()
	{
		saveObjectsToJson();
		var now = haxe.Json.stringify(stageJson);
		if(now == lastState) return;
		if(lastState != null)
		{
			history.push(lastState);
			if(history.length > 100) history.shift();
			future = [];
			unsavedProgress = true;
		}
		lastState = now;
	}

	function travel(redo:Bool)
	{
		commit();
		var from = redo ? future : history;
		if(from.length == 0) return showOutput(redo ? 'Nada para refazer' : 'Nada para desfazer', true);
		(redo ? history : future).push(lastState);
		lastState = from.pop();

		var selected = stageSprites.indexOf(currentMeta());
		var lockedIds = [for (m in locked) stageSprites.indexOf(m)];
		var markedIds = [for (m in marked) stageSprites.indexOf(m)];
		var hiddenIds = [for (i => m in stageSprites) if(!m.visible) i];
		var zoom = FlxG.camera.zoom;

		stageJson = cast haxe.Json.parse(lastState);
		dragging = null;
		updateSpriteList();
		repositionGirlfriend();
		repositionDad();
		repositionBoyfriend();
		updateStageDataUI();
		FlxG.camera.zoom = zoom;
		saveObjectsToJson();
		lastState = haxe.Json.stringify(stageJson); // evita falso "mudou" após recarregar

		var count = stageSprites.length;
		locked = [for (i in lockedIds) if(i >= 0 && i < count) stageSprites[i]];
		marked = [for (i in markedIds) if(i >= 0 && i < count) stageSprites[i]];
		for (i in hiddenIds) if(i < count) stageSprites[i].visible = false;
		if(selected >= 0 && selected < count) selectMeta(stageSprites[selected]);
		unsavedProgress = true;
		showOutput(redo ? 'Refeito' : 'Desfeito');
	}

	function centerX(m:StageEditorMetaSprite):Float
		return FlxG.camera.scroll.x * m.sprite.scrollFactor.x + (FlxG.width - m.sprite.width) / 2;

	function centerY(m:StageEditorMetaSprite):Float
		return FlxG.camera.scroll.y * m.sprite.scrollFactor.y + (FlxG.height - m.sprite.height) / 2;

	function currentMeta():StageEditorMetaSprite
	{
		var i = spriteListRadioGroup.checked;
		return i < 0 ? null : stageSprites[spriteListRadioGroup.labels.length - i - 1];
	}


	function selectMeta(meta:StageEditorMetaSprite)
	{
		var index:Int = stageSprites.indexOf(meta);
		if(index < 0) return false;

		spriteListRadioGroup.checked = spriteListRadioGroup.labels.length - index - 1;
		checkUIOnObject();
		updateSelectedUI();
		return true;
	}

	function spriteUnderMouse():StageEditorMetaSprite
	{
		var mouse = FlxG.mouse.getWorldPosition(camGame);
		var mouseX:Float = mouse.x - camGame.scroll.x;
		var mouseY:Float = mouse.y - camGame.scroll.y;
		mouse.put();

		var i:Int = stageSprites.length;
		while(--i >= 0) // o da frente primeiro
		{
			var meta = stageSprites[i];
			if(meta == null || !meta.visible) continue;

			var spr:FlxSprite = meta.sprite;
			var x:Float = spr.x - spr.offset.x - camGame.scroll.x * spr.scrollFactor.x;
			var y:Float = spr.y - spr.offset.y - camGame.scroll.y * spr.scrollFactor.y;
			var width:Float = spr.width;
			var height:Float = spr.height;
			var box = meta.atlasRect();
			if(box != null)
			{
				x += box[0];
				y += box[1];
				width = box[2];
				height = box[3];
			}
			if(mouseX >= x && mouseX <= x + width && mouseY >= y && mouseY <= y + height)
				return meta;
		}
		return null;
	}

	var focusRadioGroup:PsychUIRadioGroup;

	function screenUI()
	{
		var lowQualityCheckbox:PsychUICheckBox = null;
		var highQualityCheckbox:PsychUICheckBox = null;
		function visibilityFilterUpdate()
		{
			curFilters = 0;
			if(lowQualityCheckbox.checked) curFilters |= LOW_QUALITY;
			if(highQualityCheckbox.checked) curFilters |= HIGH_QUALITY;
		}

		spriteList_box = new PsychUIBox(25, 40, 250, 200, ['Sprite List']);
		spriteList_box.scrollFactor.set();
		spriteList_box.cameras = [camHUD];
		add(spriteList_box);
		addSpriteListBox();

		var bg:FlxSprite = new FlxSprite(0, FlxG.height - 60).makeGraphic(1, 1, FlxColor.BLACK);
		bg.cameras = [camHUD];
		bg.alpha = 0.4;
		bg.scale.set(FlxG.width, FlxG.height - bg.y);
		bg.updateHitbox();
		add(bg);
		
		var tipText:FlxText = new FlxText(0, FlxG.height - 44, 300, 'Press F1 for Help', 20);
		tipText.alignment = CENTER;
		tipText.cameras = [camHUD];
		tipText.scrollFactor.set();
		tipText.screenCenter(X);
		tipText.active = false;
		add(tipText);

		var targetTxt:FlxText = new FlxText(30, FlxG.height - 52, 300, 'Camera Target', 16);
		targetTxt.alignment = CENTER;
		targetTxt.cameras = [camHUD];
		targetTxt.scrollFactor.set();
		targetTxt.active = false;
		add(targetTxt);

		focusRadioGroup = new PsychUIRadioGroup(targetTxt.x, FlxG.height - 24, ['dad', 'boyfriend', 'gf'], 10, 0, true);
		focusRadioGroup.onClick = function() {
			//trace('Changed focus to $target');
			var point = focusOnTarget(focusRadioGroup.labels[focusRadioGroup.checked]);
			camFollow.setPosition(point.x, point.y);
			FlxG.camera.target = camFollow;
		}
		focusRadioGroup.radios[0].label = 'Opponent';
		focusRadioGroup.radios[1].label = 'Boyfriend';
		focusRadioGroup.radios[2].label = 'Girlfriend';

		for (radio in focusRadioGroup.radios)
			radio.text.size = 11;
		
		focusRadioGroup.cameras = [camHUD];
		add(focusRadioGroup);

		lowQualityCheckbox = new PsychUICheckBox(FlxG.width - 240, FlxG.height - 36, 'Can see Low Quality Sprites?', 90);
		lowQualityCheckbox.cameras = [camHUD];
		lowQualityCheckbox.onClick = visibilityFilterUpdate;
		lowQualityCheckbox.checked = false;
		add(lowQualityCheckbox);

		highQualityCheckbox = new PsychUICheckBox(FlxG.width - 120, FlxG.height - 36, 'Can see High Quality Sprites?', 90);
		highQualityCheckbox.cameras = [camHUD];
		highQualityCheckbox.onClick = visibilityFilterUpdate;
		highQualityCheckbox.checked = true;
		add(highQualityCheckbox);
		visibilityFilterUpdate();

		posTxt = new FlxText(0, 50, 500, 'X: 0\nY: 0', 24);
		posTxt.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		posTxt.borderSize = 2;
		posTxt.cameras = [camHUD];
		posTxt.screenCenter(X);
		posTxt.visible = false;
		add(posTxt);

		outputTxt = new FlxText(0, 0, 800, '', 24);
		outputTxt.alignment = CENTER;
		outputTxt.borderStyle = OUTLINE_FAST;
		outputTxt.borderSize = 1;
		outputTxt.cameras = [camHUD];
		outputTxt.screenCenter();
		outputTxt.alpha = 0;
		add(outputTxt);
	}

	function addSpriteListBox()
	{
		var tab_group = spriteList_box.getTab('Sprite List').menu;
		spriteListRadioGroup = new PsychUIRadioGroup(10, 10, [], 25, 18, false, 200);
		spriteListRadioGroup.cameras = [camHUD];
		spriteListRadioGroup.onClick = function() {
			trace('Selected sprite: ${spriteListRadioGroup.checkedRadio.label}');
			updateSelectedUI();
		}
		tab_group.add(spriteListRadioGroup);
		
		var buttonX = spriteList_box.x + spriteList_box.width - 10;
		var buttonY = spriteListRadioGroup.y - 30;
		var buttonMoveUp:PsychUIButton = new PsychUIButton(buttonX, buttonY, 'Move Up', function()
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected < 0) return;

			var selected:Int = spriteListRadioGroup.labels.length - selected - 1;
			var spr = stageSprites[selected];
			if(spr == null) return;

			var newSel:Int = Std.int(Math.min(stageSprites.length-1, selected + 1));
			stageSprites.remove(spr);
			stageSprites.insert(newSel, spr);

			updateSpriteListRadio();
		});
		buttonMoveUp.cameras = [camHUD];
		tab_group.add(buttonMoveUp);

		var buttonMoveDown:PsychUIButton = new PsychUIButton(buttonX, buttonY + 30, 'Move Down', function()
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected < 0) return;

			var selected:Int = spriteListRadioGroup.labels.length - selected - 1;
			var spr = stageSprites[selected];
			if(spr == null) return;

			var newSel:Int = Std.int(Math.max(0, selected - 1));
			stageSprites.remove(spr);
			stageSprites.insert(newSel, spr);

			updateSpriteListRadio();
		});
		buttonMoveDown.cameras = [camHUD];
		tab_group.add(buttonMoveDown);
		
		var buttonCreate:PsychUIButton = new PsychUIButton(buttonX, buttonY + 60, 'New', function() createPopup.visible = createPopup.active = true);
		buttonCreate.cameras = [camHUD];
		buttonCreate.normalStyle.bgColor = FlxColor.GREEN;
		buttonCreate.normalStyle.textColor = FlxColor.WHITE;
		tab_group.add(buttonCreate);

		var buttonDuplicate:PsychUIButton = new PsychUIButton(buttonX, buttonY + 90, 'Duplicate', duplicateSelected = function()
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected < 0) return;

			var selected:Int = spriteListRadioGroup.labels.length - selected - 1;
			var spr = stageSprites[selected];
			if(spr == null || StageData.reservedNames.contains(spr.type)) return;

			var copiedSpr = new ModchartSprite();
			var copiedMeta:StageEditorMetaSprite = new StageEditorMetaSprite(null, copiedSpr);
			for (field in Reflect.fields(spr))
			{
				if(field == 'sprite') continue; //do NOT copy sprite or it might get messy

				try
				{
					var fld:Dynamic = Reflect.getProperty(spr, field);
					if(fld is Array)
					{
						var arr:Array<Dynamic> = fld;
						arr = arr.copy();
						if(arr != null)
						{
							for (k => v in arr)
							{
								var indices:Array<Int> = v.indices;
								if(indices != null) indices = indices.copy();
	
								var offs:Array<Int> = v.offsets;
								if(offs != null) offs = offs.copy();

								fld[k] = {
									anim: v.anim,
									name: v.name,
									fps: v.fps,
									loop: v.loop,
									indices: indices,
									offsets: offs
								}
							}
						}
						fld = arr;
					}

					Reflect.setProperty(copiedMeta, field, fld);
					//trace('success? $field');
				}
				catch(e:Dynamic)
				{
					//trace('failed: $field');
				}
			}

			if(copiedMeta.isAtlas) copiedMeta.refreshAtlas();
			else if(copiedMeta.animations != null)
			{
				for (num => anim in copiedMeta.animations)
				{
					if(anim == null || anim.anim == null) continue;
	
					if(anim.indices != null && anim.indices.length > 0)
						copiedSpr.animation.addByIndices(anim.anim, anim.name, anim.indices, '', anim.fps, anim.loop);
					else
						copiedSpr.animation.addByPrefix(anim.anim, anim.name, anim.fps, anim.loop);
	
					if(anim.offsets != null && anim.offsets.length > 1)
						copiedSpr.addOffset(anim.anim, anim.offsets[0], anim.offsets[1]);
	
					if(copiedSpr.animation.curAnim == null || copiedMeta.firstAnimation == anim.anim)
						copiedSpr.playAnim(anim.anim, true);
				}
			}
			copiedMeta.setScale(copiedMeta.scale[0], copiedMeta.scale[1]);
			copiedMeta.setScrollFactor(copiedMeta.scroll[0], copiedMeta.scroll[1]);
			copiedMeta.name = findUnoccupiedName('${copiedMeta.name}_copy');
			insertMeta(copiedMeta, 1);
		});
		buttonDuplicate.cameras = [camHUD];
		buttonDuplicate.normalStyle.bgColor = FlxColor.BLUE;
		buttonDuplicate.normalStyle.textColor = FlxColor.WHITE;
		tab_group.add(buttonDuplicate);
	
		var buttonDelete:PsychUIButton = new PsychUIButton(buttonX, buttonY + 120, 'Delete', function()
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected < 0) return;

			var selected:Int = spriteListRadioGroup.labels.length - selected - 1;
			var spr = stageSprites[selected];
			if(spr == null || StageData.reservedNames.contains(spr.type)) return;

			stageSprites.remove(spr);
			spr.sprite = FlxDestroyUtil.destroy(spr.sprite);

			updateSpriteListRadio();
		});
		buttonDelete.cameras = [camHUD];
		buttonDelete.normalStyle.bgColor = FlxColor.RED;
		buttonDelete.normalStyle.textColor = FlxColor.WHITE;
		tab_group.add(buttonDelete);
	}

	function showOutput(txt:String, isError:Bool = false)
	{
		outputTxt.color = isError ? FlxColor.RED : FlxColor.WHITE;
		outputTxt.text = txt;
		outputTime = 3;
		
		if(isError) FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
		else FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}

	var createPopup:FlxSpriteGroup;
	function findUnoccupiedName(prefix = 'sprite')
	{
		var num:Int = 1;
		var name:String = 'unnamed';
		while(true)
		{
			var cantUseName:Bool = false;
			
			name = prefix + num;
			for (basic in stageSprites)
			{
				if(basic.name == name)
				{
					cantUseName = true;
					break;
				}
			}
			
			if(cantUseName)
			{
				num++;
				continue;
			}
			break;
		}
		return name;
	}

	function insertMeta(meta, insertOffset:Int = 0)
	{
		var num:Int = Std.int(Math.max(0, Math.min(spriteListRadioGroup.labels.length, spriteListRadioGroup.labels.length - spriteListRadioGroup.checked - 1 + insertOffset)));
		stageSprites.insert(num, meta);
		updateSpriteListRadio();
		createPopup.visible = createPopup.active = false;
		spriteListRadioGroup.checked = spriteListRadioGroup.labels.length - num - 1;
		updateSelectedUI();
		unsavedProgress = true;
	}

	function spriteCreatePopup()
	{
		createPopup = new FlxSpriteGroup();
		createPopup.cameras = [camHUD];
		
		var bg:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		bg.alpha = 0.6;
		bg.scale.set(300, 240);
		bg.updateHitbox();
		bg.screenCenter();
		createPopup.add(bg);

		var txt:FlxText = new FlxText(0, bg.y + 10, 180, 'New Sprite', 24);
		txt.screenCenter(X);
		txt.alignment = CENTER;
		createPopup.add(txt);

		var btnY = 320;
		var btn:PsychUIButton = new PsychUIButton(0, btnY, 'No Animation', function() loadImage('sprite'));
		btn.screenCenter(X);
		createPopup.add(btn);

		btnY += 50;
		var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Animated', function() loadImage('animatedSprite'));
		btn.screenCenter(X);
		createPopup.add(btn);

		btnY += 50;
		var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Solid Color', function() {
			var meta:StageEditorMetaSprite = new StageEditorMetaSprite({type: 'square', scale: [200, 200], name: findUnoccupiedName()}, new ModchartSprite());
			meta.sprite.makeGraphic(1, 1, FlxColor.WHITE);
			meta.sprite.scale.set(200, 200);
			meta.sprite.updateHitbox();
			meta.sprite.screenCenter();
			insertMeta(meta);
		});
		btn.screenCenter(X);
		createPopup.add(btn);
		add(createPopup);
		createPopup.visible = createPopup.active = false;
	}
	
	function updateSpriteListRadio()
	{
		var _sel:String = (spriteListRadioGroup.checkedRadio != null ? spriteListRadioGroup.checkedRadio.label : null);
		var nameList:Array<String> = [];
		for (spr in stageSprites)
		{
			if(spr == null) continue;

			switch(spr.type)
			{
				case 'gf':
					nameList.push('- Girlfriend -');
				case 'boyfriend':
					nameList.push('- Boyfriend -');
				case 'dad':
					nameList.push('- Opponent -');
				default:
					nameList.push(spr.name);
			}
		}
		nameList.reverse();
		
		spriteListRadioGroup.labels = nameList;
		for (radio in spriteListRadioGroup.radios)
		{
			if(radio.label == _sel)
			{
				spriteListRadioGroup.checkedRadio = radio;
				break;
			}
		}

		final maxNum:Int = 19;
		spriteList_box.resize(250, Std.int(Math.min(maxNum, spriteListRadioGroup.labels.length) * 25 + 35));
	}

	function editorUI()
	{
		UI_box = new PsychUIBox(FlxG.width - 225, 10, 200, 400, ['Meta', 'Data', 'Object', 'Extra']);
		UI_box.cameras = [camHUD];
		UI_box.scrollFactor.set();
		add(UI_box);
		UI_box.selectedName = 'Data';

		UI_stagebox = new PsychUIBox(FlxG.width - 275, 25, 250, 100, ['Stage']);
		UI_stagebox.cameras = [camHUD];
		UI_stagebox.scrollFactor.set();
		add(UI_stagebox);
		UI_box.y += UI_stagebox.y + UI_stagebox.height;

		addDataTab();
		addObjectTab();
		addMetaTab();
		addStageTab();
		addExtraTab();
	}

	var extraInfo:FlxText;
	function addExtraTab()
	{
		var tab_group = UI_box.getTab('Extra').menu;

		tab_group.add(new PsychUIButton(10, 8, 'Imagens...', function()
		{
			openSubState(new StageAssetBrowser(camHUD, stageJson.directory, addAsset));
		}, 180));

		tab_group.add(new FlxText(10, 36, 180, 'Personagem extra / tag:'));
		var charInput = new PsychUIInputText(10, 52, 85, 'bf', 8);
		var tagInput = new PsychUIInputText(105, 52, 85, 'extra1', 8);
		var playerCheck = new PsychUICheckBox(10, 74, 'Lado player', 60);
		var singCheck = new PsychUICheckBox(105, 74, 'Canta c/ BF', 60);
		var frontCheck = new PsychUICheckBox(10, 96, 'Na frente', 60);
		tab_group.add(charInput);
		tab_group.add(tagInput);
		tab_group.add(playerCheck);
		tab_group.add(singCheck);
		tab_group.add(frontCheck);

		tab_group.add(new PsychUIButton(10, 122, 'Add extra', function()
		{
			var tag:String = tagInput.text.trim();
			if(!~/^[A-Za-z_][A-Za-z0-9_]*$/.match(tag) || StageData.reservedNames.contains(tag))
			{
				showOutput('Tag invalida!', true);
				return;
			}
			if(stageJson.extras == null) stageJson.extras = [];
			for (extra in stageJson.extras)
				if(extra.tag == tag)
				{
					showOutput('Essa tag ja existe!', true);
					return;
				}
			// nasce no meio da camera
			stageJson.extras.push({tag: tag, character: charInput.text.trim(),
				x: Math.round(FlxG.camera.scroll.x + FlxG.width / 2), y: Math.round(FlxG.camera.scroll.y + FlxG.height / 2),
				isPlayer: playerCheck.checked, sing: singCheck.checked ? 'player' : 'opponent', front: frontCheck.checked});
			unsavedProgress = true;
			updateExtraInfo();
		}, 85));
		tab_group.add(new PsychUIButton(105, 122, 'Tirar ultimo', function()
		{
			if(stageJson.extras != null) stageJson.extras.pop();
			unsavedProgress = true;
			updateExtraInfo();
		}, 85));

		tab_group.add(new FlxText(10, 150, 180, 'Mudanca: tempo (s) / duracao:'));
		var timeStepper = new PsychUINumericStepper(10, 166, 1, 0, 0, 3600, 2);
		var durationStepper = new PsychUINumericStepper(105, 166, 0.25, 0, 0, 60, 2);
		tab_group.add(timeStepper);
		tab_group.add(durationStepper);
		tab_group.add(new FlxText(10, 186, 180, 'Trocar imagem (opcional):'));
		var imageInput = new PsychUIInputText(10, 202, 180, '', 8);
		tab_group.add(imageInput);

		tab_group.add(new PsychUIButton(10, 224, 'Add mudanca', function()
		{
			var selected = getSelected(false);
			if(selected == null)
			{
				showOutput('Selecione um objeto na lista!', true);
				return;
			}
			var reserved:Bool = StageData.reservedNames.contains(selected.type);
			var x:Float = selected.x;
			var y:Float = selected.y;
			var char:Character = switch(selected.type)
			{
				case 'gf': gf;
				case 'dad': dad;
				case 'boyfriend': boyfriend;
				default: null;
			}
			if(char != null) // o grupo do jogo nao inclui o offset do personagem
			{
				x -= char.positionArray[0];
				y -= char.positionArray[1];
			}
			var image:String = imageInput.text.trim();
			if(stageJson.changes == null) stageJson.changes = [];
			stageJson.changes.push({time: timeStepper.value, target: reserved ? selected.type : selected.name,
				x: x, y: y, alpha: selected.alpha, duration: durationStepper.value,
				image: (reserved || image.length < 1) ? null : image});
			unsavedProgress = true;
			updateExtraInfo();
		}, 85));
		tab_group.add(new PsychUIButton(105, 224, 'Tirar ultima', function()
		{
			if(stageJson.changes != null) stageJson.changes.pop();
			unsavedProgress = true;
			updateExtraInfo();
		}, 85));

		tab_group.add(new PsychUIButton(10, 252, 'Gerar Lua', saveScript, 180));
		var animInput = new PsychUIInputText(10, 318, 100, '', 8);
		tab_group.add(new FlxText(10, 304, 180, 'Anim do Atlas (label/simbolo):'));
		tab_group.add(animInput);
		tab_group.add(new PsychUIButton(118, 315, 'Tocar', function()
		{
			var selected = getSelected();
			var name:String = animInput.text.trim();
			if(selected == null || !selected.isAtlas || name.length < 1)
			{
				showOutput('Selecione um Atlas e digite a animacao.', true);
				return;
			}
			#if flxanimate
			if(!backend.AtlasTools.has(cast selected.sprite, name))
			{
				showOutput('O Atlas nao tem "$name".', true);
				return;
			}
			#end
			if(selected.animations == null) selected.animations = [];
			var found:Bool = false;
			for (anim in selected.animations)
				if(anim.anim == name) found = true;
			if(!found) selected.animations.push({anim: name, name: name, fps: 24, loop: true, indices: [], offsets: [0, 0]});
			selected.firstAnimation = name;
			selected.refreshAtlas();
			unsavedProgress = true;
		}, 70));
		extraInfo = new FlxText(10, 278, 180, '');
		tab_group.add(extraInfo);
		updateExtraInfo();
	}

	function updateExtraInfo()
	{
		if(extraInfo == null) return;
		var extras:Int = stageJson.extras == null ? 0 : stageJson.extras.length;
		var changes:Int = stageJson.changes == null ? 0 : stageJson.changes.length;
		extraInfo.text = 'Extras: $extras | Mudancas: $changes\nSalve tambem o JSON (aba Data).';
	}

	function addAsset(asset:StageAsset)
	{
		var type:String = asset.kind == 'PNG' ? 'sprite' : 'animatedSprite';
		insertMeta(new StageEditorMetaSprite({type: type, name: findUnoccupiedName()}, new ModchartSprite()));
		var selected = getSelected();
		if(selected == null) return;
		tryLoadImage(selected, asset.key);
		selected.sprite.x = Math.round(FlxG.camera.scroll.x + FlxG.width / 2 - selected.sprite.width / 2);
		selected.sprite.y = Math.round(FlxG.camera.scroll.y + FlxG.height / 2 - selected.sprite.height / 2);
		unsavedProgress = true;
	}

	function saveScript()
	{
		#if MODS_ALLOWED
		var folder:String = (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
			? Paths.mods('${Mods.currentModDirectory}/stages') : Paths.mods('stages');
		var path:String = '$folder/$lastLoadedStage.lua';
		if(FileSystem.exists(path) && !StringTools.startsWith(File.getContent(path), StageScript.MARK))
		{
			showOutput('Ja existe um Lua feito a mao, nao vou apagar.', true);
			return;
		}
		if(!FileSystem.exists(folder)) FileSystem.createDirectory(folder);
		File.saveContent(path, StageScript.build(stageJson.extras == null ? [] : stageJson.extras,
			stageJson.changes == null ? [] : stageJson.changes));
		showOutput('Salvo em $path');
		#else
		showOutput('Precisa de MODS_ALLOWED.', true);
		#end
	}

	var directoryDropDown:PsychUIDropDownMenu;
	var uiInputText:PsychUIInputText;
	var hideGirlfriendCheckbox:PsychUICheckBox;
	var zoomStepper:PsychUINumericStepper;
	var cameraSpeedStepper:PsychUINumericStepper;
	var camDadStepperX:PsychUINumericStepper;
	var camDadStepperY:PsychUINumericStepper;
	var camGfStepperX:PsychUINumericStepper;
	var camGfStepperY:PsychUINumericStepper;
	var camBfStepperX:PsychUINumericStepper;
	var camBfStepperY:PsychUINumericStepper;

	function addDataTab()
	{
		var tab_group = UI_box.getTab('Data').menu;

		var objX = 10;
		var objY = 20;
		tab_group.add(new FlxText(objX, objY - 18, 150, 'Compiled Assets:'));

		var folderList:Array<String> = [''];
		#if sys
		for (folder in FileSystem.readDirectory('assets/'))
			if(FileSystem.isDirectory('assets/$folder') && folder != 'shared' && !Mods.ignoreModFolders.contains(folder))
				folderList.push(folder);
		#end

		var saveButton:PsychUIButton = new PsychUIButton(UI_box.width - 90, UI_box.height - 50, 'Save', function() {
			saveData();
		});
		tab_group.add(saveButton);

		directoryDropDown = new PsychUIDropDownMenu(objX, objY, folderList, function(sel:Int, selected:String) {
			stageJson.directory = selected;
			saveObjectsToJson();
			FlxTransitionableState.skipNextTransIn = FlxTransitionableState.skipNextTransOut = true;
			MusicBeatState.switchState(new StageEditorState(lastLoadedStage, stageJson));
		});
		directoryDropDown.selectedLabel = stageJson.directory;

		objY += 50;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'UI Style:'));
		uiInputText = new PsychUIInputText(objX, objY, 100, stageJson.stageUI != null ? stageJson.stageUI : '', 8);
		uiInputText.onChange = function(old:String, cur:String) stageJson.stageUI = uiInputText.text;

		objY += 30;
		hideGirlfriendCheckbox = new PsychUICheckBox(objX, objY, 'Hide Girlfriend?', 100);
		hideGirlfriendCheckbox.onClick = function()
		{
			stageJson.hide_girlfriend = hideGirlfriendCheckbox.checked;
			gf.visible = !hideGirlfriendCheckbox.checked;
			if(focusRadioGroup.checked > -1)
			{
				var point = focusOnTarget(focusRadioGroup.labels[focusRadioGroup.checked]);
				camFollow.setPosition(point.x, point.y);
			}
		};
		hideGirlfriendCheckbox.checked = !gf.visible;

		objY += 50;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Camera Offsets:'));

		objY += 20;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Opponent:'));

		var cx:Float = 0;
		var cy:Float = 0;
		if(stageJson.camera_opponent != null && stageJson.camera_opponent.length > 1)
		{
			cx = stageJson.camera_opponent[0];
			cy = stageJson.camera_opponent[1];
		}
		camDadStepperX = new PsychUINumericStepper(objX, objY, 50, cx, -10000, 10000, 0);
		camDadStepperY = new PsychUINumericStepper(objX + 80, objY, 50, cy, -10000, 10000, 0);
		camDadStepperX.onValueChange = camDadStepperY.onValueChange = function() {
			if(stageJson.camera_opponent == null) stageJson.camera_opponent = [0, 0];
			stageJson.camera_opponent[0] = camDadStepperX.value;
			stageJson.camera_opponent[1] = camDadStepperY.value;
			_updateCamera();
		};

		objY += 40;
		var cx:Float = 0;
		var cy:Float = 0;
		if(stageJson.camera_girlfriend != null && stageJson.camera_girlfriend.length > 1)
		{
			cx = stageJson.camera_girlfriend[0];
			cy = stageJson.camera_girlfriend[1];
		}
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Girlfriend:'));
		camGfStepperX = new PsychUINumericStepper(objX, objY, 50, cx, -10000, 10000, 0);
		camGfStepperY = new PsychUINumericStepper(objX + 80, objY, 50, cy, -10000, 10000, 0);
		camGfStepperX.onValueChange = camGfStepperY.onValueChange = function() {
			if(stageJson.camera_girlfriend == null) stageJson.camera_girlfriend = [0, 0];
			stageJson.camera_girlfriend[0] = camGfStepperX.value;
			stageJson.camera_girlfriend[1] = camGfStepperY.value;
			_updateCamera();
		};

		objY += 40;
		var cx:Float = 0;
		var cy:Float = 0;
		if(stageJson.camera_boyfriend != null && stageJson.camera_boyfriend.length > 1)
		{
			cx = stageJson.camera_boyfriend[0];
			cy = stageJson.camera_boyfriend[1];
		}
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Boyfriend:'));
		camBfStepperX = new PsychUINumericStepper(objX, objY, 50, cx, -10000, 10000, 0);
		camBfStepperY = new PsychUINumericStepper(objX + 80, objY, 50, cy, -10000, 10000, 0);
		camBfStepperX.onValueChange = camBfStepperY.onValueChange = function() {
			if(stageJson.camera_boyfriend == null) stageJson.camera_boyfriend = [0, 0];
			stageJson.camera_boyfriend[0] = camBfStepperX.value;
			stageJson.camera_boyfriend[1] = camBfStepperY.value;
			_updateCamera();
		};

		objY += 50;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Camera Data:'));
		objY += 20;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Zoom:'));
		zoomStepper = new PsychUINumericStepper(objX, objY, 0.05, stageJson.defaultZoom, minZoom, maxZoom, 2);
		zoomStepper.onValueChange = function() {
			stageJson.defaultZoom = zoomStepper.value;
			FlxG.camera.zoom = stageJson.defaultZoom;
		};

		tab_group.add(new FlxText(objX + 80, objY - 18, 100, 'Speed:'));
		cameraSpeedStepper = new PsychUINumericStepper(objX + 80, objY, 0.1, stageJson.camera_speed != null ? stageJson.camera_speed : 1, 0, 10, 2);
		cameraSpeedStepper.onValueChange = function() {
			stageJson.camera_speed = cameraSpeedStepper.value;
			FlxG.camera.followLerp = 0.04 * stageJson.camera_speed;
		};
		FlxG.camera.followLerp = 0.04 * cameraSpeedStepper.value;

		tab_group.add(hideGirlfriendCheckbox);
		tab_group.add(camDadStepperX);
		tab_group.add(camDadStepperY);
		tab_group.add(camGfStepperX);
		tab_group.add(camGfStepperY);
		tab_group.add(camBfStepperX);
		tab_group.add(camBfStepperY);
		tab_group.add(zoomStepper);
		tab_group.add(cameraSpeedStepper);
		
		tab_group.add(uiInputText);
		tab_group.add(directoryDropDown);
	}
	
	function _updateCamera()
	{
		if(focusRadioGroup.checked > -1)
		{
			var point = focusOnTarget(focusRadioGroup.labels[focusRadioGroup.checked]);
			camFollow.setPosition(point.x, point.y);
		}
	}

	var colorInputText:PsychUIInputText;
	var nameInputText:PsychUIInputText;
	var imgTxt:FlxText;

	var scaleStepperX:PsychUINumericStepper;
	var scaleStepperY:PsychUINumericStepper;
	var scrollStepperX:PsychUINumericStepper;
	var scrollStepperY:PsychUINumericStepper;
	var angleStepper:PsychUINumericStepper;
	var alphaStepper:PsychUINumericStepper;

	var antialiasingCheckbox:PsychUICheckBox;
	var flipXCheckBox:PsychUICheckBox;
	var flipYCheckBox:PsychUICheckBox;
	var lowQualityCheckbox:PsychUICheckBox;
	var highQualityCheckbox:PsychUICheckBox;

	function getSelected(blockReserved:Bool = true)
	{
		var selected:Int = spriteListRadioGroup.checked;
		if(selected >= 0)
		{
			var spr = stageSprites[spriteListRadioGroup.labels.length - selected - 1];
			if(spr != null && (!blockReserved || !StageData.reservedNames.contains(spr.type)))
				return spr;
		}
		return null;
	}

	function addObjectTab()
	{
		var tab_group = UI_box.getTab('Object').menu;

		var objX = 10;
		var objY = 30;
		tab_group.add(new FlxText(objX, objY - 18, 150, 'Name (for Lua/HScript):'));
		nameInputText = new PsychUIInputText(objX, objY, 120, '', 8);
		nameInputText.customFilterPattern = ~/[^a-zA-Z0-9_\-]*/g;
		nameInputText.onChange = function(old:String, cur:String) {
			// change name
			var selected = getSelected();
			if(selected != null)
			{
				var changedName:String = nameInputText.text;
				if(changedName.length < 1)
				{
					showOutput('Sprite name cannot be empty!', true);
					return;
				}
				
				if(StageData.reservedNames.contains(changedName))
				{
					showOutput('To avoid conflicts, this name cannot be used!', true);
					return;
				}

				for (basic in stageSprites)
				{
					if (selected != basic && basic.name == changedName)
					{
						showOutput('Name "$changedName" is already in use!', true);
						return;
					}
				}

				selected.name = changedName;
				spriteListRadioGroup.checkedRadio.label = selected.name;
				outputTime = 0;
				outputTxt.alpha = 0;
			}
		};
		tab_group.add(nameInputText);

		objY += 35;
		imgTxt = new FlxText(objX, objY - 15, 200, 'Image: ', 8);
		var imgButton:PsychUIButton = new PsychUIButton(objX, objY, 'Change Image', function() {
			trace('attempt to load image');
			loadImage();
		});
		tab_group.add(imgButton);
		tab_group.add(imgTxt);
		
		var animationsButton:PsychUIButton = new PsychUIButton(objX + 90, objY, 'Animations', function() {
			var selected = getSelected();
			if(selected == null)
				return;

			if(selected.type != 'animatedSprite')
			{
				showOutput('Only Animated Sprites can hold Animation data.', true);
				return;
			}

			if(selected.isAtlas)
			{
				showOutput('Atlas: use "Anim do Atlas" na aba Extra.', true);
				return;
			}

			destroySubStates = false;
			persistentDraw = false;
			animationEditor.target = selected;
			unsavedProgress = true;
			openSubState(animationEditor);
		});
		tab_group.add(animationsButton);
		
		objY += 45;
		tab_group.add(new FlxText(objX, objY - 18, 80, 'Color:'));
		colorInputText = new PsychUIInputText(objX, objY, 80, 'FFFFFF', 8);
		colorInputText.filterMode = ONLY_ALPHANUMERIC;
		colorInputText.onChange = function(old:String, cur:String) {
			// change color
			var selected = getSelected();
			if(selected != null)
				selected.color = colorInputText.text;
		};
		tab_group.add(colorInputText);

		function updateScale()
		{
			// scale
			var selected = getSelected();
			if(selected != null)
				selected.setScale(scaleStepperX.value, scaleStepperY.value);
		}
		
		objY += 45;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Scale (X/Y):'));
		scaleStepperX = new PsychUINumericStepper(objX, objY, 0.05, 1, 0.05, 10, 2);
		scaleStepperY = new PsychUINumericStepper(objX + 70, objY, 0.05, 1, 0.05, 10, 2);
		scaleStepperX.onValueChange = scaleStepperY.onValueChange = updateScale;
		tab_group.add(scaleStepperX);
		tab_group.add(scaleStepperY);

		function updateScroll()
		{
			// scroll factor
			var selected = getSelected();
			if(selected != null)
				selected.setScrollFactor(scrollStepperX.value, scrollStepperY.value);
		}

		objY += 40;
		tab_group.add(new FlxText(objX, objY - 18, 150, 'Scroll Factor (X/Y):'));
		scrollStepperX = new PsychUINumericStepper(objX, objY, 0.05, 1, 0, 10, 2);
		scrollStepperY = new PsychUINumericStepper(objX + 70, objY, 0.05, 1, 0, 10, 2);
		scrollStepperX.onValueChange = scrollStepperY.onValueChange = updateScroll;
		tab_group.add(scrollStepperX);
		tab_group.add(scrollStepperY);
		
		objY += 40;
		tab_group.add(new FlxText(objX, objY - 18, 80, 'Opacity:'));
		alphaStepper = new PsychUINumericStepper(objX, objY, 0.1, 1, 0, 1, 2, true);
		alphaStepper.onValueChange = function() {
			// alpha/opacity
			var selected = getSelected();
			if(selected != null)
				selected.alpha = alphaStepper.value;
		};
		tab_group.add(alphaStepper);

		antialiasingCheckbox = new PsychUICheckBox(objX + 90, objY, 'Anti-Aliasing', 80);
		antialiasingCheckbox.onClick = function()
		{
			// antialiasing
			var selected = getSelected();
			if(selected != null)
			{
				if(selected.type != 'square')
					selected.antialiasing = antialiasingCheckbox.checked;
				else
				{
					antialiasingCheckbox.checked = false;
					selected.antialiasing = false;
				}
			}
		};
		tab_group.add(antialiasingCheckbox);

		objY += 40;
		tab_group.add(new FlxText(objX, objY - 18, 80, 'Angle:'));
		angleStepper = new PsychUINumericStepper(objX, objY, 10, 0, 0, 360, 0);
		angleStepper.onValueChange = function() {
			// alpha/opacity
			var selected = getSelected();
			if(selected != null)
				selected.angle = angleStepper.value;
		};
		tab_group.add(angleStepper);

		function updateFlip()
		{
			//flip X and flip Y
			var selected = getSelected();
			if(selected != null)
			{
				if(selected.type != 'square')
				{
					selected.flipX = flipXCheckBox.checked;
					selected.flipY = flipYCheckBox.checked;
				}
				else
				{
					flipXCheckBox.checked = flipYCheckBox.checked = false;
					selected.flipX = selected.flipY = false;
				}
			}
		}

		objY += 25;
		flipXCheckBox = new PsychUICheckBox(objX, objY, 'Flip X', 60);
		flipXCheckBox.onClick = updateFlip;
		flipYCheckBox = new PsychUICheckBox(objX + 90, objY, 'Flip Y', 60);
		flipYCheckBox.onClick = updateFlip;
		tab_group.add(flipXCheckBox);
		tab_group.add(flipYCheckBox);

		objY += 45;
		function recalcFilter()
		{
			// low and/or high quality
			var selected = getSelected();
			if(selected != null)
			{
				var filt = 0;
				if(lowQualityCheckbox.checked) filt |= LOW_QUALITY;
				if(highQualityCheckbox.checked) filt |= HIGH_QUALITY;
				selected.filters = filt;
			}
		};
		tab_group.add(new FlxText(objX + 60, objY - 18, 100, 'Visible in:'));
		lowQualityCheckbox = new PsychUICheckBox(objX, objY, 'Low Quality', 70);
		highQualityCheckbox = new PsychUICheckBox(objX + 90, objY, 'High Quality', 70);
		lowQualityCheckbox.onClick = recalcFilter;
		highQualityCheckbox.onClick = recalcFilter;
		tab_group.add(lowQualityCheckbox);
		tab_group.add(highQualityCheckbox);
	}

	var oppDropdown:PsychUIDropDownMenu;
	var gfDropdown:PsychUIDropDownMenu;
	var plDropdown:PsychUIDropDownMenu;
	function addMetaTab()
	{
		var tab_group = UI_box.getTab('Meta').menu;

		var characterList = Mods.mergeAllTextsNamed('data/characterList.txt');
		var foldersToCheck:Array<String> = Mods.directoriesWithFile(Paths.getSharedPath(), 'characters/');
		for (folder in foldersToCheck)
			for (file in FileSystem.readDirectory(folder))
				if(file.toLowerCase().endsWith('.json'))
				{
					var charToCheck:String = file.substr(0, file.length - 5);
					if(!characterList.contains(charToCheck))
						characterList.push(charToCheck);
				}

		if(characterList.length < 1) characterList.push(''); //Prevents crash
		
		var objX = 10;
		var objY = 20;

		var openPreloadButton:PsychUIButton = new PsychUIButton(objX, objY, 'Preload List', function() {
			var lockedList:Array<String> = [];
			var currentMap:Map<String, LoadFilters> = [];
			for (spr in stageSprites)
			{
				if(spr == null || StageData.reservedNames.contains(spr.type)) continue;

				switch(spr.type)
				{
					case 'sprite', 'animatedSprite':
						if(spr.image != null && spr.image.length > 0 && !lockedList.contains(spr.image))
							lockedList.push(spr.image);
				}
			}

			if(stageJson.preload != null)
			{
				for (field in Reflect.fields(stageJson.preload))
				{
					if(!currentMap.exists(field) && !lockedList.contains(field))
						currentMap.set(field, Reflect.field(stageJson.preload, field));
				}
			}

			destroySubStates = true;
			openSubState(new PreloadListSubState(function(newSave:Map<String, LoadFilters>)
			{
				var len:Int = 0;
				for (name in newSave.keys())
					len++;

				stageJson.preload = {};
				for (key => value in newSave)
				{
					Reflect.setField(stageJson.preload, key, value);
				}
				unsavedProgress = true;
				showOutput('Saved new Preload List with $len files/folders!');
			}, lockedList, currentMap));
		});

		function setMetaData(data:String, char:String)
		{
			if(stageJson._editorMeta == null) stageJson._editorMeta = {dad: 'dad', gf: 'gf', boyfriend: 'bf'};
			Reflect.setField(stageJson._editorMeta, data, char);
		}

		objY += 60;
		oppDropdown = new PsychUIDropDownMenu(objX, objY, characterList, function(sel:Int, selected:String)
		{
			if(selected == null || selected.length < 1) return;
			dad.changeCharacter(selected);
			setMetaData('dad', selected);
			repositionDad();
		});
		oppDropdown.selectedLabel = dad.curCharacter;

		objY += 60;
		gfDropdown = new PsychUIDropDownMenu(objX, objY, characterList, function(sel:Int, selected:String)
		{
			if(selected == null || selected.length < 1) return;
			gf.changeCharacter(selected);
			setMetaData('gf', selected);
			repositionGirlfriend();
		});
		gfDropdown.selectedLabel = gf.curCharacter;

		objY += 60;
		plDropdown = new PsychUIDropDownMenu(objX, objY, characterList, function(sel:Int, selected:String)
		{
			if(selected == null || selected.length < 1) return;
			boyfriend.changeCharacter(selected);
			setMetaData('boyfriend', selected);
			repositionBoyfriend();
		});
		plDropdown.selectedLabel = boyfriend.curCharacter;

		tab_group.add(openPreloadButton);
		tab_group.add(new FlxText(plDropdown.x, plDropdown.y - 18, 100, 'Player:'));
		tab_group.add(plDropdown);
		tab_group.add(new FlxText(gfDropdown.x, gfDropdown.y - 18, 100, 'Girlfriend:'));
		tab_group.add(gfDropdown);
		tab_group.add(new FlxText(oppDropdown.x, oppDropdown.y - 18, 100, 'Opponent:'));
		tab_group.add(oppDropdown);
	}

	var stageDropDown:PsychUIDropDownMenu;
	function addStageTab()
	{
		var tab_group = UI_stagebox.getTab('Stage').menu;
		var reloadStage:PsychUIButton = new PsychUIButton(140, 10, 'Reload', function()
		{
			#if DISCORD_ALLOWED
			DiscordClient.changePresence('Editando um cenário', 'Stage: ' + lastLoadedStage);
			#end

			stageJson = StageData.getStageFile(lastLoadedStage);
			updateSpriteList();
			updateStageDataUI();
			reloadCharacters();
			reloadStageDropDown();
		});

		var dummyStage:PsychUIButton = new PsychUIButton(140, 40, 'Load Template', function()
		{
			#if DISCORD_ALLOWED
			DiscordClient.changePresence('Editando um cenário', 'New Stage');
			#end

			stageJson = StageData.dummy();
			updateSpriteList();
			updateStageDataUI();
			reloadCharacters();
		});
		dummyStage.normalStyle.bgColor = FlxColor.RED;
		dummyStage.normalStyle.textColor = FlxColor.WHITE;

		stageDropDown = new PsychUIDropDownMenu(10, 30, [''], function(sel:Int, selected:String)
		{
			var characterPath:String = 'stages/$selected.json';
			var path:String = Paths.getPath(characterPath, TEXT, null, true);
			#if MODS_ALLOWED
			if (FileSystem.exists(path))
			#else
			if (Assets.exists(path))
			#end
			{
				stageJson = StageData.getStageFile(selected);
				lastLoadedStage = selected;
				#if DISCORD_ALLOWED
				DiscordClient.changePresence('Editando um cenário', 'Stage: ' + lastLoadedStage);
				#end
				updateSpriteList();
				updateStageDataUI();
				reloadCharacters();
				reloadStageDropDown();
			}
			else
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				reloadStageDropDown();
			}
		});
		reloadStageDropDown();

		tab_group.add(new FlxText(stageDropDown.x, stageDropDown.y - 18, 60, 'Stage:'));
		tab_group.add(reloadStage);
		tab_group.add(dummyStage);
		tab_group.add(stageDropDown);
	}
	
	function updateStageDataUI()
	{
		updateExtraInfo();
		//input texts
		uiInputText.text = (stageJson.stageUI != null ? stageJson.stageUI : '');
		//checkboxes
		hideGirlfriendCheckbox.checked = (stageJson.hide_girlfriend);
		gf.visible = !hideGirlfriendCheckbox.checked;
		//steppers
		zoomStepper.value = FlxG.camera.zoom = stageJson.defaultZoom;
		
		if(stageJson.camera_speed != null) cameraSpeedStepper.value = stageJson.camera_speed;
		else cameraSpeedStepper.value = 1;
		FlxG.camera.followLerp = 0.04 * cameraSpeedStepper.value;

		if(stageJson.camera_opponent != null && stageJson.camera_opponent.length > 1)
		{
			camDadStepperX.value = stageJson.camera_opponent[0];
			camDadStepperY.value = stageJson.camera_opponent[1];
		}
		else camDadStepperX.value = camDadStepperY.value = 0;

		if(stageJson.camera_girlfriend != null && stageJson.camera_girlfriend.length > 1)
		{
			camGfStepperX.value = stageJson.camera_girlfriend[0];
			camGfStepperY.value = stageJson.camera_girlfriend[1];
		}
		else camGfStepperX.value = camGfStepperY.value = 0;

		if(stageJson.camera_boyfriend != null && stageJson.camera_boyfriend.length > 1)
		{
			camBfStepperX.value = stageJson.camera_boyfriend[0];
			camBfStepperY.value = stageJson.camera_boyfriend[1];
		}
		else camBfStepperX.value = camBfStepperY.value = 0;

		if(focusRadioGroup.checked > -1)
		{
			var point = focusOnTarget(focusRadioGroup.labels[focusRadioGroup.checked]);
			camFollow.setPosition(point.x, point.y);
		}
		loadJsonAssetDirectory();
	}

	function updateSelectedUI()
	{
		posTxt.visible = false;
		var selected = getSelected(false);
		if(selected == null) return;

		var displayX:Float = Math.round(selected.x);
		var displayY:Float = Math.round(selected.y);
		
		var char:Character = cast selected.sprite;
		if(char != null)
		{
			displayX -= char.positionArray[0];
			displayY -= char.positionArray[1];
		}

		posTxt.text = 'X: $displayX\nY: $displayY';
		posTxt.visible = true;

		var selected = getSelected();
		if(selected == null) return;

		// Texts/Input Texts
		colorInputText.text = selected.color;
		nameInputText.text = selected.name;
		imgTxt.text = 'Image: ' + selected.image;

		// Steppers
		if (selected.type != 'square')
		{
			scaleStepperX.decimals = scaleStepperY.decimals = 2;
			scaleStepperX.max = scaleStepperY.max = 10;
			scaleStepperX.min = scaleStepperY.min = 0.05;
			scaleStepperX.step = scaleStepperY.step = 0.05;
		}
		else
		{
			scaleStepperX.decimals = scaleStepperY.decimals = 0;
			scaleStepperX.max = scaleStepperY.max = 10000;
			scaleStepperX.min = scaleStepperY.min = 50;
			scaleStepperX.step = scaleStepperY.step = 50;
		}
		scaleStepperX.value = selected.scale[0];
		scaleStepperY.value = selected.scale[1];
		scrollStepperX.value = selected.scroll[0];
		scrollStepperY.value = selected.scroll[1];
		angleStepper.value = selected.angle;
		alphaStepper.value = selected.alpha;

		// Checkboxes
		antialiasingCheckbox.checked = selected.antialiasing;
		flipXCheckBox.checked = selected.flipX;
		flipYCheckBox.checked = selected.flipY;
		lowQualityCheckbox.checked = (selected.filters & LOW_QUALITY) == LOW_QUALITY;
		highQualityCheckbox.checked = (selected.filters & HIGH_QUALITY) == HIGH_QUALITY;
	}

	function reloadCharacters()
	{
		if(stageJson._editorMeta != null)
		{
			gf.changeCharacter(stageJson._editorMeta.gf);
			dad.changeCharacter(stageJson._editorMeta.dad);
			boyfriend.changeCharacter(stageJson._editorMeta.boyfriend);
		}
		repositionGirlfriend();
		repositionDad();
		repositionBoyfriend();

		focusRadioGroup.checked = -1;
		FlxG.camera.target = null;
		var point = focusOnTarget('boyfriend');
		FlxG.camera.scroll.set(point.x - FlxG.width/2, point.y - FlxG.height/2);
		FlxG.camera.zoom = stageJson.defaultZoom;
		oppDropdown.selectedLabel = dad.curCharacter;
		gfDropdown.selectedLabel = gf.curCharacter;
		plDropdown.selectedLabel = boyfriend.curCharacter;
	}
	
	function reloadStageDropDown()
	{
		var stageList:Array<String> = [];
		var foldersToCheck:Array<String> = Mods.directoriesWithFile(Paths.getSharedPath(), 'stages/');
		for (folder in foldersToCheck)
			for (file in FileSystem.readDirectory(folder))
				if(file.toLowerCase().endsWith('.json'))
				{
					var stageToCheck:String = file.substr(0, file.length - '.json'.length);
					if(!stageList.contains(stageToCheck))
						stageList.push(stageToCheck);
				}

		if(stageList.length < 1) stageList.push('');
		stageDropDown.list = stageList;
		stageDropDown.selectedLabel = lastLoadedStage;
		directoryDropDown.selectedLabel = stageJson.directory;
	}

	function checkUIOnObject()
	{
		if(UI_box.selectedName == 'Object')
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected >= 0)
			{
				var spr = stageSprites[spriteListRadioGroup.labels.length - selected - 1];
				if(spr != null && StageData.reservedNames.contains(spr.type))
					UI_box.selectedName = 'Data';
			}
			else UI_box.selectedName = 'Data';
		}
	}

	public function UIEvent(id:String, sender:Dynamic)
	{
		switch(id)
		{
			case PsychUIRadioGroup.CLICK_EVENT, PsychUIBox.CLICK_EVENT:
				if(sender == spriteListRadioGroup || sender == UI_box)
					checkUIOnObject();
				
			case PsychUICheckBox.CLICK_EVENT:
				unsavedProgress = true;

			case PsychUIInputText.CHANGE_EVENT, PsychUINumericStepper.CHANGE_EVENT:
				unsavedProgress = true;
		}
	}

	var outputTime:Float = 0;
	override function update(elapsed:Float)
	{
		if(createPopup.visible && (FlxG.mouse.justPressedRight || (FlxG.mouse.justPressed && !FlxG.mouse.overlaps(createPopup, camHUD))))
			createPopup.visible = createPopup.active = false;

		for (basic in stageSprites)
			basic.update(curFilters, elapsed);

		super.update(elapsed);
		
		tick(elapsed);
		outputTime = Math.max(0, outputTime - elapsed);
		outputTxt.alpha = outputTime;

		if(PsychUIInputText.focusOn != null) return;

		if(FlxG.keys.justPressed.ESCAPE)
		{
			if(!unsavedProgress)
			{
				MusicBeatState.switchState(new states.editors.MasterEditorMenu());
				FlxG.sound.playMusic(Paths.music('freakyMenu'));
			}
			else openSubState(new ExitConfirmationPrompt());
			return;
		}

		if(FlxG.keys.justPressed.W && !FlxG.keys.pressed.CONTROL)
		{
			spriteListRadioGroup.checked = FlxMath.wrap(spriteListRadioGroup.checked - 1, 0, spriteListRadioGroup.labels.length-1);
			trace(spriteListRadioGroup.checked);
			checkUIOnObject();
			updateSelectedUI();
		}
		else if(FlxG.keys.justPressed.S && !FlxG.keys.pressed.CONTROL)
		{
			spriteListRadioGroup.checked = FlxMath.wrap(spriteListRadioGroup.checked + 1, 0, spriteListRadioGroup.labels.length-1);
			trace(spriteListRadioGroup.checked);
			checkUIOnObject();
			updateSelectedUI();
		}

		if(FlxG.keys.justPressed.F1 || (helpBg.visible && FlxG.keys.justPressed.ESCAPE))
		{
			helpBg.visible = !helpBg.visible;
			helpTexts.visible = helpBg.visible;
		}

		#if FLX_DEBUG
		if(FlxG.keys.justPressed.F3)
		#else
		if(FlxG.keys.justPressed.F2)
		#end
		{
			UI_box.visible = !UI_box.visible;
			UI_box.active = !UI_box.active;

			var objs = [UI_stagebox, spriteListRadioGroup, spriteList_box, toolBox];
			for (obj in objs)
			{
				obj.visible = UI_box.visible;
				if(!(obj is FlxText)) obj.active = UI_box.active;
			}
			spriteListRadioGroup.updateRadioItems();
		}
		
		if(FlxG.keys.justPressed.F12)
			showSelectionQuad = !showSelectionQuad;
		
		var shiftMult:Float = 1;
		var ctrlMult:Float = 1;
		if(FlxG.keys.pressed.SHIFT) shiftMult = 4;
		if(FlxG.keys.pressed.CONTROL) ctrlMult = 0.25;

		// CAMERA CONTROLS
		var camX:Float = 0;
		var camY:Float = 0;
		var camMove:Float = elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.J) camX -= camMove;
		if (FlxG.keys.pressed.K) camY += camMove;
		if (FlxG.keys.pressed.L) camX += camMove;
		if (FlxG.keys.pressed.I) camY -= camMove;

		if(camX != 0 || camY != 0)
		{
			FlxG.camera.scroll.x += camX;
			FlxG.camera.scroll.y += camY;
			if(FlxG.camera.target != null) FlxG.camera.target = null;
			if(focusRadioGroup.checked > -1) focusRadioGroup.checked = -1;
		}

		var lastZoom = FlxG.camera.zoom;
		if(FlxG.keys.justPressed.R && !FlxG.keys.pressed.CONTROL)
			FlxG.camera.zoom = stageJson.defaultZoom;
		else if (FlxG.keys.pressed.E && FlxG.camera.zoom < maxZoom)
			FlxG.camera.zoom = Math.min(maxZoom, FlxG.camera.zoom + elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);
		else if (FlxG.keys.pressed.Q && FlxG.camera.zoom > minZoom)
			FlxG.camera.zoom = Math.max(minZoom, FlxG.camera.zoom - elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);
		
		// SPRITE X/Y
		var shiftMult:Float = 1;
		var ctrlMult:Float = 1;
		if(FlxG.keys.pressed.SHIFT) shiftMult = 4;
		if(FlxG.keys.pressed.CONTROL) ctrlMult = 0.2;

		var moveX:Float = 0;
		var moveY:Float = 0;
		if (FlxG.keys.justPressed.LEFT) moveX -= 5 * shiftMult * ctrlMult;
		if (FlxG.keys.justPressed.RIGHT) moveX += 5 * shiftMult * ctrlMult;
		if (FlxG.keys.justPressed.UP) moveY -= 5 * shiftMult * ctrlMult;
		if (FlxG.keys.justPressed.DOWN) moveY += 5 * shiftMult * ctrlMult;

		if(FlxG.mouse.pressedRight && (FlxG.mouse.deltaScreenX != 0 || FlxG.mouse.deltaScreenY != 0))
		{
			moveX += FlxG.mouse.deltaScreenX * ctrlMult;
			moveY += FlxG.mouse.deltaScreenY * ctrlMult;
			_updateCamera();
		}

		// arrastar com o botão esquerdo
		if(FlxG.mouse.justPressed && !helpBg.visible && !createPopup.visible && UI_box.visible && camDrag < 0
			&& !FlxG.mouse.overlaps(UI_box, camHUD) && !FlxG.mouse.overlaps(UI_stagebox, camHUD)
			&& !FlxG.mouse.overlaps(spriteList_box, camHUD) && !overTools())
		{
			var clicked:StageEditorMetaSprite = spriteUnderMouse();
			if(clicked != null && selectMeta(clicked) && !locked.contains(clicked))
			{
				if(FlxG.keys.pressed.SHIFT) toggleMark(clicked);
				
				dragging = clicked;
				var mouse = FlxG.mouse.getWorldPosition(camGame);
				dragMouseX = mouse.x;
				dragMouseY = mouse.y;
				mouse.put();
				dragStartX = clicked.x;
				dragStartY = clicked.y;
			}
		}

		if(dragging != null)
		{
			if(FlxG.mouse.pressed)
			{
				var mouse = FlxG.mouse.getWorldPosition(camGame);
				var targetX:Float = dragStartX + mouse.x - dragMouseX;
				var targetY:Float = dragStartY + mouse.y - dragMouseY;
				mouse.put();
				var step:Int = FlxG.keys.pressed.ALT ? 10 : (grid.visible ? 50 : 0);
				if(step > 0) // encaixa na grade
				{
					targetX = Math.round(targetX / step) * step;
					targetY = Math.round(targetY / step) * step;
				}
				moveX = Math.round(targetX) - dragging.x;
				moveY = Math.round(targetY) - dragging.y;
			}
			else
			{
				if(dragging.x != dragStartX || dragging.y != dragStartY) unsavedProgress = true;
								dragging = null;
			}
		}

		var keys = FlxG.keys.justPressed;
		var sel = currentMeta();
		var free = sel != null && !locked.contains(sel);

		// os outros marcados acompanham o objeto selecionado
		if(free && marked.contains(sel) && (moveX != 0 || moveY != 0))
			for (m in marked) if(m != sel && usable(m)) place(m, m.x + moveX, m.y + moveY);

		if(FlxG.keys.pressed.CONTROL)
		{
			if(keys.D && duplicateSelected != null) duplicateSelected();
			if(keys.S) saveData();
			if(keys.C && sel != null) { posClipboard = [sel.x, sel.y]; showOutput('Posição copiada'); }
			if(keys.V && free && posClipboard != null)
			{
				
				moveX = posClipboard[0] - sel.x;
				moveY = posClipboard[1] - sel.y;
				unsavedProgress = true;
			}
			if((keys.Z || keys.Y) && dragging == null && camDrag < 0)
			{
				travel(keys.Y);
				return;
			}
		}
		else
		{
			if(keys.G) { grid.visible = !grid.visible; showOutput(grid.visible ? 'Grade ligada (50 px)' : 'Grade desligada'); }
			if(sel != null)
			{
				if(keys.B)
				{
					if(!locked.remove(sel)) locked.push(sel);
					showOutput(locked.contains(sel) ? 'Objeto bloqueado' : 'Objeto desbloqueado');
				}
				if(keys.V) sel.visible = !sel.visible;
				if(keys.F)
				{
					var mid = sel.sprite.getMidpoint();
					FlxG.camera.target = null;
					FlxG.camera.scroll.set(mid.x - FlxG.width/2, mid.y - FlxG.height/2);
					mid.put();
				}
				var layer = (keys.PAGEUP ? 1 : 0) - (keys.PAGEDOWN ? 1 : 0);
				var index = stageSprites.indexOf(sel);
				if(layer != 0 && index + layer >= 0 && index + layer < stageSprites.length)
				{
					reorder(sel, index + layer);
				}
			}
			if(free && !StageData.reservedNames.contains(sel.type))
			{
				var turn = (keys.PERIOD ? 1 : 0) - (keys.COMMA ? 1 : 0);
				var grow = (keys.M ? 1 : 0) - (keys.N ? 1 : 0);
				var fade = (keys.RBRACKET ? 1 : 0) - (keys.LBRACKET ? 1 : 0);
				if(turn != 0 || grow != 0 || fade != 0 || keys.X || keys.Y)
				{
					
					var factor = 1 + grow * 0.05 * shiftMult * ctrlMult;
					sel.angle += turn * shiftMult;
					if(grow != 0) sel.setScale(sel.scale[0] * factor, sel.scale[1] * factor);
					sel.alpha = FlxMath.bound(sel.alpha + fade * 0.1, 0, 1);
					if(keys.X) sel.flipX = !sel.flipX;
					if(keys.Y) sel.flipY = !sel.flipY;
					updateSelectedUI();
					unsavedProgress = true;
				}
			}
		}

		// mouse: roda = zoom, botão do meio = mover câmera
		var overUI = UI_box.visible && (FlxG.mouse.overlaps(UI_box, camHUD) || FlxG.mouse.overlaps(UI_stagebox, camHUD)
			|| FlxG.mouse.overlaps(spriteList_box, camHUD) || overTools());
		if(FlxG.mouse.wheel != 0 && !overUI)
			FlxG.camera.zoom = FlxMath.bound(FlxG.camera.zoom * (FlxG.mouse.wheel > 0 ? 1.1 : 0.9), minZoom, maxZoom);
		if(FlxG.mouse.pressedMiddle)
		{
			FlxG.camera.target = null;
			FlxG.camera.scroll.x -= FlxG.mouse.deltaScreenX / FlxG.camera.zoom;
			FlxG.camera.scroll.y -= FlxG.mouse.deltaScreenY / FlxG.camera.zoom;
		}
		if(!free) moveX = moveY = 0;

		if(moveX != 0 || moveY != 0)
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected < 0) return;

			var spr = stageSprites[spriteListRadioGroup.labels.length - selected - 1];
			if(spr != null)
			{
				var displayX:Float, displayY:Float;
				spr.x = displayX = Math.round(spr.x + moveX);
				spr.y = displayY = Math.round(spr.y + moveY);
				var char:Character = cast spr.sprite;
				switch(spr.type)
				{
					case 'boyfriend':
						stageJson.boyfriend[0] = displayX = spr.x - char.positionArray[0];
						stageJson.boyfriend[1] = displayY = spr.y - char.positionArray[1];
					case 'gf':
						stageJson.girlfriend[0] = displayX = spr.x - char.positionArray[0];
						stageJson.girlfriend[1] = displayY = spr.y - char.positionArray[1];
					case 'dad':
						stageJson.opponent[0] = displayX = spr.x - char.positionArray[0];
						stageJson.opponent[1] = displayY = spr.y - char.positionArray[1];
				}
				posTxt.text = 'X: $displayX\nY: $displayY';
			}
		}
	}

	var curFilters:LoadFilters = (LOW_QUALITY)|(HIGH_QUALITY);
	override function draw()
	{
		if(persistentDraw || subState == null)
		{

			for (basic in stageSprites)
				if(basic.visible)
					basic.draw(curFilters);
	
			if(showSelectionQuad && spriteListRadioGroup.checkedRadio != null)
			{
				var spr = stageSprites[spriteListRadioGroup.labels.length - spriteListRadioGroup.checked - 1];
				if(spr != null) drawDebugOnCamera(spr.sprite, spr.atlasRect());
			}
		}

		super.draw();
	}

	function focusOnTarget(target:String)
	{
		var focusPoint:FlxPoint = FlxPoint.weak(0, 0);
		switch(target)
		{
			case 'boyfriend':
				focusPoint.x += boyfriend.getMidpoint().x - boyfriend.cameraPosition[0] - 100;
				focusPoint.y += boyfriend.getMidpoint().y + boyfriend.cameraPosition[1] - 100;
				if(stageJson.camera_boyfriend != null && stageJson.camera_boyfriend.length > 1)
				{
					focusPoint.x += stageJson.camera_boyfriend[0];
					focusPoint.y += stageJson.camera_boyfriend[1];
				}
			case 'dad':
				focusPoint.x += dad.getMidpoint().x + dad.cameraPosition[0] + 150;
				focusPoint.y += dad.getMidpoint().y + dad.cameraPosition[1] - 100;
				if(stageJson.camera_opponent != null && stageJson.camera_opponent.length > 1)
				{
					focusPoint.x += stageJson.camera_opponent[0];
					focusPoint.y += stageJson.camera_opponent[1];
				}
			case 'gf':
				if(gf.visible)
				{
					focusPoint.x += gf.getMidpoint().x + gf.cameraPosition[0];
					focusPoint.y += gf.getMidpoint().y + gf.cameraPosition[1];
				}

				if(stageJson.camera_girlfriend != null && stageJson.camera_girlfriend.length > 1)
				{
					focusPoint.x += stageJson.camera_girlfriend[0];
					focusPoint.y += stageJson.camera_girlfriend[1];
				}
		}
		return focusPoint;
	}

	function repositionGirlfriend()
	{
		gf.setPosition(stageJson.girlfriend[0], stageJson.girlfriend[1]);
		gf.x += gf.positionArray[0];
		gf.y += gf.positionArray[1];
	}
	function repositionDad()
	{
		dad.setPosition(stageJson.opponent[0], stageJson.opponent[1]);
		dad.x += dad.positionArray[0];
		dad.y += dad.positionArray[1];
	}
	function repositionBoyfriend()
	{
		boyfriend.setPosition(stageJson.boyfriend[0], stageJson.boyfriend[1]);
		boyfriend.x += boyfriend.positionArray[0];
		boyfriend.y += boyfriend.positionArray[1];
	}
	
	public function drawDebugOnCamera(spr:FlxSprite, ?box:Array<Float>):Void
	{
		if (spr == null || (box == null && !spr.isOnScreen(FlxG.camera)))
			return;

		@:privateAccess
		var lineSize:Int = Std.int(Math.max(2, Math.floor(3 / FlxG.camera.zoom)));

		var sprX:Float = spr.x - spr.offset.x;
		var sprY:Float = spr.y - spr.offset.y;
		var sprWidth:Int = Std.int(spr.frameWidth * spr.scale.x);
		var sprHeight:Int = Std.int(spr.frameHeight * spr.scale.y);
		if(box != null)
		{
			sprX += box[0];
			sprY += box[1];
			sprWidth = Std.int(box[2]);
			sprHeight = Std.int(box[3]);
		}
		for (num => sel in selectionSprites.members)
		{
			sel.x = sprX;
			sel.y = sprY;
			switch(num)
			{
				case 0: //Top
					sel.setGraphicSize(sprWidth, lineSize);
				case 1: //Bottom
					sel.setGraphicSize(sprWidth, lineSize);
					sel.y += sprHeight - lineSize;
				case 2: //Left
					sel.setGraphicSize(lineSize, sprHeight);
				case 3: //Right
					sel.setGraphicSize(lineSize, sprHeight);
					sel.x += sprWidth - lineSize;
			}
			sel.updateHitbox();
			sel.scrollFactor.set(spr.scrollFactor.x, spr.scrollFactor.y);
		}
		selectionSprites.draw();
	}

	// save

	function saveObjectsToJson()
	{
		stageJson.objects = [];
		for (basic in stageSprites)
			stageJson.objects.push(basic.formatToJson());
	}

	function saveData()
	{
		if(_file != null) return;

		saveObjectsToJson();
		var data = haxe.Json.stringify(stageJson, '\t');
		if (data.length > 0)
		{
			_file = new FileReference();
			_file.addEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
			_file.addEventListener(Event.CANCEL, onSaveCancel);
			_file.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_file.save(data, '$lastLoadedStage.json');
		}
	}

	var _file:FileReference;
	function onSaveComplete(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		FlxG.log.notice('Successfully saved file.');
	}

	/**
		* Called when the save file dialog is cancelled.
		*/
	function onSaveCancel(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	/**
		* Called if there is an error while saving the gameplay recording.
		*/
	function onSaveError(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		FlxG.log.error('Problem saving file');
	}

	var _makeNewSprite = null;
	public function loadImage(onNewSprite:String = null) {
		if(_file != null) return;

		_makeNewSprite = onNewSprite;
		_file = new FileReference();
		_file.addEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onLoadComplete);
		_file.addEventListener(Event.CANCEL, onLoadCancel);
		_file.addEventListener(IOErrorEvent.IO_ERROR, onLoadError);

		final filters = [new FileFilter('PNG (Image)', '*.png'), new FileFilter('XML (Sparrow)', '*.xml'), new FileFilter('JSON (Aseprite)', '*.json'), new FileFilter('TXT (Packer)', '*.txt')];
		_file.browse(#if !mac filters #else [] #end);
	}
	
	private function onLoadComplete(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onLoadComplete);
		_file.removeEventListener(Event.CANCEL, onLoadCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onLoadError);

		#if sys
		var fullPath:String = null;
		@:privateAccess
		if(_file.__path != null) fullPath = _file.__path;

		function loadSprite(imageToLoad:String)
		{
			if(_makeNewSprite != null)
			{
				if(_makeNewSprite == 'animatedSprite' && !Paths.fileExists('images/$imageToLoad.xml', TEXT) &&
					!Paths.fileExists('images/$imageToLoad.json', TEXT) && !Paths.fileExists('images/$imageToLoad.txt', TEXT))
				{
					showOutput('No Animation file found with the same name of the image!', true);
					_makeNewSprite = null;
					_file = null;
					return;
				}
				insertMeta(new StageEditorMetaSprite({type: _makeNewSprite, name: findUnoccupiedName()}, new ModchartSprite()));
			}
			var selected = getSelected();
			tryLoadImage(selected, imageToLoad);
			
			if(_makeNewSprite != null)
			{
				selected.sprite.x = Math.round(FlxG.camera.scroll.x + FlxG.width/2 - selected.sprite.width/2);
				selected.sprite.y = Math.round(FlxG.camera.scroll.y + FlxG.height/2 - selected.sprite.height/2);
				posTxt.visible = true;
				posTxt.text = 'X: ${selected.sprite.x}\nY: ${selected.sprite.y}';
			}
			_makeNewSprite = null;
		}
		_file = null;

		if(fullPath != null)
		{
			fullPath = fullPath.replace('\\', '/');
			var exePath = Sys.getCwd().replace('\\', '/');
			if(fullPath.startsWith(exePath))
			{
				fullPath = fullPath.substr(exePath.length);
				if((fullPath.startsWith('assets/') #if MODS_ALLOWED || fullPath.startsWith('mods/') #end) && fullPath.contains('/images/'))
				{
					loadSprite(fullPath.substring(fullPath.indexOf('/images/') + '/images/'.length, fullPath.lastIndexOf('.')));
					//trace('Inside Psych Engine Folder');
					return;
				}
			}

			createPopup.visible = createPopup.active = false;
			#if MODS_ALLOWED
			var modFolder:String = (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0) ? Paths.mods('${Mods.currentModDirectory}/images/') : Paths.mods('images/');
			openSubState(new BasePrompt(480, 160, 'This file is not inside Psych Engine.', function(state:BasePrompt)
			{
				var txt:FlxText = new FlxText(0, state.bg.y + 60, 460, 'Copy to: "$modFolder"?', 11);
				txt.alignment = CENTER;
				txt.screenCenter(X);
				txt.cameras = state.cameras;
				state.add(txt);
				
				var btnY = 390;
				var btn:PsychUIButton = new PsychUIButton(0, btnY, 'OK', function() {
					var fileName:String = fullPath.substring(fullPath.lastIndexOf('/') + 1, fullPath.lastIndexOf('.'));
					var pathNoExt:String = fullPath.substring(0, fullPath.lastIndexOf('.'));
					function saveFile(ext:String)
					{
						var p1:String = '$pathNoExt.$ext';
						var p2:String = modFolder + '$fileName.$ext';
						trace(p1, p2);
						if(FileSystem.exists(p1))
							File.saveBytes(p2, File.getBytes(p1));
					}

					FileSystem.createDirectory(modFolder);
					saveFile('png');
					saveFile('xml');
					saveFile('txt');
					saveFile('json');
					loadSprite(fileName);
					state.close();
				});
				btn.normalStyle.bgColor = FlxColor.GREEN;
				btn.normalStyle.textColor = FlxColor.WHITE;
				btn.screenCenter(X);
				btn.x -= 100;
				btn.cameras = state.cameras;
				state.add(btn);

				var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Cancel', function()
				{
					_makeNewSprite = null;
					state.close();
				});
				btn.screenCenter(X);
				btn.x += 100;
				btn.cameras = state.cameras;
				state.add(btn);
			}));
			#else
			showOutput('ERROR! File cannot be used, move it to "assets" and recompile.', true);
			#end
		}
		_file = null;
		#else
		trace('File couldn\'t be loaded! You aren\'t on Desktop, are you?');
		#end
	}

	function tryLoadImage(spr:StageEditorMetaSprite, imgPath:String)
	{
		if(spr == null || StageData.reservedNames.contains(spr.type) || spr.type == 'square' || imgPath == null) return;

		spr.image = imgPath;
		updateSelectedUI();
	}

	/**
		* Called when the save file dialog is cancelled.
		*/
	private function onLoadCancel(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onLoadComplete);
		_file.removeEventListener(Event.CANCEL, onLoadCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onLoadError);
		_file = null;
		
		if(_makeNewSprite != null)
		{
			createPopup.visible = createPopup.active = false;
			_makeNewSprite = null;
		}
		trace('Cancelled file loading.');
	}

	/**
		* Called if there is an error while saving the gameplay recording.
		*/
	private function onLoadError(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onLoadComplete);
		_file.removeEventListener(Event.CANCEL, onLoadCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onLoadError);
		_file = null;

		if(_makeNewSprite != null)
		{
			createPopup.visible = createPopup.active = false;
			_makeNewSprite = null;
		}
		trace('Problem loading file');
	}

	override function destroy()
	{
		destroySubStates = true;
		animationEditor.destroy();
		super.destroy();
	}
}

class StageEditorMetaSprite
{
	public var sprite:FlxSprite;
	public var visible(get, set):Bool;
	function get_visible() return sprite.visible;
	function set_visible(v:Bool) return (sprite.visible = v);

	// basic variables for all types
	public var type:String;

	// variables for all types that aren't Character
	public var name:String;
	public var filters:LoadFilters = (LOW_QUALITY)|(HIGH_QUALITY);
	public var x(get, set):Float;
	public var y(get, set):Float;
	public var alpha(get, set):Float;
	public var angle(get, set):Float;
	function get_x() return sprite.x;
	function set_x(v:Float) return (sprite.x = v);
	function get_y() return sprite.y;
	function set_y(v:Float) return (sprite.y = v);
	function get_alpha() return sprite.alpha;
	function set_alpha(v:Float) return (sprite.alpha = v);
	function get_angle() return sprite.angle;
	function set_angle(v:Float) return (sprite.angle = v);

	public var color(default, set):String = 'FFFFFF';
	function set_color(v:String)
	{
		sprite.color = CoolUtil.colorFromString(v);
		return (color = v);
	}
	public var image(default, set):String = 'unknown';
	public var isAtlas(get, never):Bool;
	function get_isAtlas():Bool
	{
		#if flxanimate
		return Std.isOfType(sprite, FlxAnimate);
		#else
		return false;
		#end
	}

	// recria o sprite como Atlas mantendo posicao e ajustes
	public function refreshAtlas(?path:String)
	{
		#if flxanimate
		if(path == null) path = image;
		var old:FlxSprite = sprite;
		var spr:FlxAnimate = StageData.atlasSprite({x: old.x, y: old.y, image: path,
			animations: animations, firstAnimation: firstAnimation,
			scale: [scale[0], scale[1]], scroll: scroll, alpha: old.alpha, angle: old.angle,
			flipX: old.flipX, flipY: old.flipY, antialiasing: antialiasing});
		spr.color = old.color;
		sprite = spr;
		boxKey = null;
		old.destroy();
		#end
	}

	var boxKey:String;
	var box:Array<Float>;
	// area do Atlas em relacao a posicao (ele nao tem frameWidth como o PNG)
	public function atlasRect():Array<Float>
	{
		if(!isAtlas) return null;
		var key:String = '$image|$firstAnimation';
		if(boxKey != key)
		{
			boxKey = key;
			box = null;
			#if sys
			var file:String = Paths.getPath('images/$image/Animation.json', TEXT);
			try box = backend.AtlasTools.bounds(file.substr(0, file.lastIndexOf('/')), firstAnimation)
			catch(e:Dynamic) trace('ERROR! tamanho do atlas $image: $e');
			#end
			if(box == null) box = [0, 0, 100, 100];
		}
		return [box[0] * sprite.scale.x, box[1] * sprite.scale.y, box[2] * sprite.scale.x, box[3] * sprite.scale.y];
	}

	function set_image(v:String)
	{
		#if flxanimate
		if(type == 'animatedSprite' && StageData.isAtlas(v))
		{
			refreshAtlas(v);
			return (image = v);
		}
		if(isAtlas) // voltou para PNG/XML
		{
			var old:FlxSprite = sprite;
			sprite = new ModchartSprite(old.x, old.y);
			sprite.scale.set(scale[0], scale[1]);
			sprite.scrollFactor.set(scroll[0], scroll[1]);
			sprite.alpha = old.alpha;
			sprite.angle = old.angle;
			sprite.color = old.color;
			old.destroy();
		}
		#end
		try
		{
			switch(type)
			{
				case 'sprite':
					sprite.loadGraphic(Paths.image(v));
				case 'animatedSprite':
					sprite.frames = Paths.getAtlas(v);
			}
		}
		catch (e:Dynamic) {}
		sprite.updateHitbox();
		return (image = v);
	}

	public var scroll:Array<Float> = [1, 1];
	public function setScrollFactor(scrX:Null<Float> = null, scrY:Null<Float> = null)
	{
		scroll[0] = (scrX != null ? scrX : scroll[0]);
		scroll[1] = (scrY != null ? scrY : scroll[1]);
		sprite.scrollFactor.set(scroll[0], scroll[1]);
	}

	public var scale:Array<Float> = [1, 1];
	public var antialiasing(default, set):Bool = true;
	function set_antialiasing(v:Bool)
	{
		sprite.antialiasing = (v && ClientPrefs.data.antialiasing);
		return (antialiasing = v);
	}

	public function setScale(wid:Null<Float> = null, hei:Null<Float> = null)
	{
		scale[0] = (wid != null ? wid : scale[0]);
		scale[1] = (hei != null ? hei : scale[1]);
		sprite.scale.set(scale[0], scale[1]);
		if(!isAtlas) sprite.updateHitbox();
	}
	
	public var flipX(get, set):Bool;
	public var flipY(get, set):Bool;
	function get_flipX() return sprite.flipX;
	function set_flipX(v:Bool) return (sprite.flipX = (v && type != 'square'));
	function get_flipY() return sprite.flipY;
	function set_flipY(v:Bool) return (sprite.flipY = (v && type != 'square'));

	// "animatedSprite" only variables
	public var firstAnimation:String;
	public var animations:Array<AnimArray>;

	public function new(data:Dynamic, spr:FlxSprite)
	{
		this.sprite = spr;
		if(data == null) return;

		this.type = data.type;
		switch(this.type)
		{
			case 'sprite', 'square', 'animatedSprite':
				for (v in ['name', 'image', 'scale', 'scroll', 'color', 'filters', 'antialiasing'])
				{
					var dat:Dynamic = Reflect.field(data, v);
					if(dat != null) Reflect.setField(this, v, dat);
				}

				if(this.type == 'animatedSprite')
				{
					this.animations = data.animations;
					this.firstAnimation = data.firstAnimation;
				}
		}
	}

	public function formatToJson()
	{
		var obj:Dynamic = {type: type};
		switch(type)
		{
			case 'square', 'sprite', 'animatedSprite':
				obj.name = name;
				obj.x = x;
				obj.y = y;
				obj.scale = scale;
				obj.scroll = scroll;
				obj.alpha = alpha;
				obj.angle = angle;
				obj.color = color;
				obj.filters = filters;

				if(type != 'square')
				{
					obj.flipX = flipX;
					obj.flipY = flipY;
					obj.image = image;
					obj.antialiasing = antialiasing;
					if(type == 'animatedSprite')
					{
						obj.animations = animations;
						obj.firstAnimation = firstAnimation;
					}
				}
		}
		return obj;
	}

	public function update(curFilters:LoadFilters, elapsed:Float)
	{
		if((curFilters & filters) != 0 || StageData.reservedNames.contains(type))
			sprite.update(elapsed);
	}

	public function draw(curFilters:LoadFilters)
	{
		if((curFilters & filters) != 0 || StageData.reservedNames.contains(type))
			sprite.draw();
	}
}

class StageEditorAnimationSubstate extends MusicBeatSubstate {
	var bg:FlxSprite;
	var originalZoom:Float;
	var originalCamPoint:FlxPoint;
	var originalPosition:FlxPoint;
	var originalCamTarget:FlxObject;
	var originalAlpha:Float = 1;
	public var target:StageEditorMetaSprite;
	
	var curAnim:Int = 0;
	var animsTxtGroup:FlxTypedGroup<FlxText>;

	var UI_animationbox:PsychUIBox;
	var camHUD:FlxCamera = cast(FlxG.state, StageEditorState).camHUD;
	public function new()
	{
		super();

		var grid:FlxBackdrop = new FlxBackdrop(FlxGridOverlay.createGrid(50, 50, 100, 100, true, 0xFFAAAAAA, 0xFF666666));
		add(grid);
		
		animsTxtGroup = new FlxTypedGroup<FlxText>();
		animsTxtGroup.cameras = [camHUD];
		add(animsTxtGroup);
		
		UI_animationbox = new PsychUIBox(FlxG.width - 320, 20, 300, 250, ['Animations']);
		UI_animationbox.cameras = [camHUD];
		UI_animationbox.scrollFactor.set();
		add(UI_animationbox);
		addAnimationsUI();

		openCallback = function()
		{
			curAnim = 0;
			originalZoom = FlxG.camera.zoom;
			originalCamPoint = FlxPoint.weak(FlxG.camera.scroll.x, FlxG.camera.scroll.y);
			originalPosition = FlxPoint.weak(target.x, target.y);
			originalCamTarget = FlxG.camera.target;
			originalAlpha = target.alpha;
			FlxG.camera.zoom = 0.5;
			FlxG.camera.scroll.set(0, 0);

			target.alpha = 1;
			target.sprite.screenCenter();
			add(target.sprite);
			reloadAnimList();
			trace('Opened substate');
		};

		closeCallback = function()
		{
			FlxG.camera.zoom = originalZoom;
			FlxG.camera.scroll.set(originalCamPoint.x, originalCamPoint.y);
			FlxG.camera.target = originalCamTarget;

			target.x = originalPosition.x;
			target.y = originalPosition.y;
			target.alpha = originalAlpha;
			remove(target.sprite);

			if(target.animations.length > 0)
			{
				if(target.firstAnimation == null) target.firstAnimation = target.animations[0].anim;
				playAnim(target.firstAnimation);
			}
		};
	}

	var animationDropDown:PsychUIDropDownMenu;
	var animationInputText:PsychUIInputText;
	var animationNameInputText:PsychUIInputText;
	var animationIndicesInputText:PsychUIInputText;
	var animationFramerate:PsychUINumericStepper;
	var animationLoopCheckBox:PsychUICheckBox;
	var mainAnimTxt:FlxText;
	function addAnimationsUI()
	{
		var tab_group = UI_animationbox.getTab('Animations').menu;

		animationInputText = new PsychUIInputText(15, 85, 80, '', 8);
		animationNameInputText = new PsychUIInputText(animationInputText.x, animationInputText.y + 35, 150, '', 8);
		animationIndicesInputText = new PsychUIInputText(animationNameInputText.x, animationNameInputText.y + 40, 250, '', 8);
		animationFramerate = new PsychUINumericStepper(animationInputText.x + 170, animationInputText.y, 1, 24, 0, 240, 0);
		animationLoopCheckBox = new PsychUICheckBox(animationNameInputText.x + 170, animationNameInputText.y - 1, 'Should it Loop?', 100);

		animationDropDown = new PsychUIDropDownMenu(15, animationInputText.y - 55, [''], function(selectedAnimation:Int, pressed:String) {
			var anim:AnimArray = target.animations[selectedAnimation];
			if(anim == null) return;

			animationInputText.text = anim.anim;
			animationNameInputText.text = anim.name;
			animationLoopCheckBox.checked = anim.loop;
			animationFramerate.value = anim.fps;

			var indicesStr:String = anim.indices.toString();
			animationIndicesInputText.text = indicesStr.substr(1, indicesStr.length - 2);
		});

		mainAnimTxt = new FlxText(160, animationDropDown.y - 18, 0, 'Main Anim.: ');
		var initAnimButton:PsychUIButton = new PsychUIButton(160, animationDropDown.y, 'Main Animation', function() {
			var anim:AnimArray = target.animations[curAnim];
			if(anim == null) return;

			mainAnimTxt.text = 'Main Anim.: ${anim.anim}';
			target.firstAnimation = anim.anim;
		});
		tab_group.add(mainAnimTxt);
		tab_group.add(initAnimButton);

		var addUpdateButton:PsychUIButton = new PsychUIButton(40, animationIndicesInputText.y + 35, 'Add/Update', function() {
			if(animationInputText.text == '') return;

			var indices:Array<Int> = [];
			var indicesStr:Array<String> = animationIndicesInputText.text.trim().split(',');
			if(indicesStr.length > 1) {
				for (i in 0...indicesStr.length) {
					var index:Int = Std.parseInt(indicesStr[i]);
					if(indicesStr[i] != null && indicesStr[i] != '' && !Math.isNaN(index) && index > -1) {
						indices.push(index);
					}
				}
			}

			var lastAnim:String = (target.animations[curAnim] != null) ? target.animations[curAnim].anim : '';
			var lastOffsets:Array<Int> = null;
			for (anim in target.animations)
				if(animationInputText.text == anim.anim)
				{
					lastOffsets = anim.offsets;
					cast (target.sprite, ModchartSprite).animOffsets.remove(animationInputText.text);
					target.sprite.animation.remove(animationInputText.text);
					target.animations.remove(anim);
				}

			var addedAnim:AnimArray = {
				anim: animationInputText.text,
				name: animationNameInputText.text,
				fps: Math.round(animationFramerate.value),
				loop: animationLoopCheckBox.checked,
				indices: indices,
				offsets: lastOffsets
			};

			if(addedAnim.indices != null && addedAnim.indices.length > 0)
				target.sprite.animation.addByIndices(addedAnim.anim, addedAnim.name, addedAnim.indices, '', addedAnim.fps, addedAnim.loop);
			else
				target.sprite.animation.addByPrefix(addedAnim.anim, addedAnim.name, addedAnim.fps, addedAnim.loop);

			target.animations.push(addedAnim);
			reloadAnimList();
			playAnim(addedAnim.anim, true);

			curAnim = target.animations.length - 1;
			updateTextColors();
			trace('Added/Updated animation: ' + animationInputText.text);
		});

		var removeButton:PsychUIButton = new PsychUIButton(160, animationIndicesInputText.y + 35, 'Remove', function()
		{
			for (anim in target.animations)
			{
				if(animationInputText.text == anim.anim)
				{
					var targetSprite:ModchartSprite = cast (target.sprite, ModchartSprite);
					var resetAnim:Bool = false;
					if(targetSprite.animation.curAnim != null && anim.anim == targetSprite.animation.curAnim.name) resetAnim = true;

					if(targetSprite.animOffsets.exists(anim.anim))
						targetSprite.animOffsets.remove(anim.anim);

					target.animations.remove(anim);
					targetSprite.animation.remove(anim.anim);

					if(resetAnim && target.animations.length > 0)
					{
						curAnim = FlxMath.wrap(curAnim, 0, target.animations.length-1);
						playAnim(target.animations[curAnim].anim, true);
						updateTextColors();
					}
					else if(target.animations.length < 1)
						target.sprite.animation.curAnim = null;

					trace('Removed animation: ' + animationInputText.text);
					reloadAnimList();
					break;
				}
			}
		});

		tab_group.add(new FlxText(animationDropDown.x, animationDropDown.y - 18, 0, 'Animations:'));
		tab_group.add(new FlxText(animationInputText.x, animationInputText.y - 18, 0, 'Animation name:'));
		tab_group.add(new FlxText(animationFramerate.x, animationFramerate.y - 18, 0, 'Framerate:'));
		tab_group.add(new FlxText(animationNameInputText.x, animationNameInputText.y - 18, 0, 'Animation Symbol Name/Tag:'));
		tab_group.add(new FlxText(animationIndicesInputText.x, animationIndicesInputText.y - 18, 0, 'ADVANCED - Animation Indices:'));

		tab_group.add(animationInputText);
		tab_group.add(animationNameInputText);
		tab_group.add(animationIndicesInputText);
		tab_group.add(animationFramerate);
		tab_group.add(animationLoopCheckBox);
		tab_group.add(addUpdateButton);
		tab_group.add(removeButton);
		tab_group.add(animationDropDown);
	}

	function reloadAnimList()
	{
		if(target.animations == null) target.animations = [];
		else if(target.animations.length > 0) playAnim(target.animations[0].anim, true);
		curAnim = 0;

		for (text in animsTxtGroup)
			text.kill();

		var spr:ModchartSprite = cast (target.sprite, ModchartSprite);
		if(target.animations.length > 0)
		{
			if(target.firstAnimation == null || !target.sprite.animation.exists(target.firstAnimation))
				target.firstAnimation = target.animations[0].anim;

			mainAnimTxt.text = 'Main Anim.: ${target.firstAnimation}';
		}
		else
		{
			target.firstAnimation = null;
			mainAnimTxt.text = '(No Main Animation)';
		}

		for (num => anim in target.animations)
		{
			var text:FlxText = animsTxtGroup.recycle(FlxText);
			text.x = 10;
			text.y = 32 + (20 * num);
			text.fieldWidth = 400;
			text.fieldHeight = 20;
			if(anim.offsets != null)
				text.text = '${anim.anim}: ${spr.animOffsets.get(anim.anim)}';
			else
				text.text = '${anim.anim}: No offsets';

			text.setFormat(null, 16, FlxColor.WHITE, LEFT, OUTLINE_FAST, FlxColor.BLACK);
			text.scrollFactor.set();
			text.borderSize = 1;
			animsTxtGroup.add(text);
		}
		updateTextColors();
		reloadAnimationDropDown();
	}
	
	function reloadAnimationDropDown() {
		var animList:Array<String> = [];
		for (anim in target.animations) animList.push(anim.anim);
		if(animList.length < 1) animList.push('NO ANIMATIONS'); //Prevents crash

		animationDropDown.list = animList;
	}

	inline function updateTextColors()
	{
		for (num => text in animsTxtGroup)
		{
			text.color = FlxColor.WHITE;
			if(num == curAnim) text.color = FlxColor.LIME;
		}
	}

	function playAnim(name:String, force:Bool = false)
	{
		var spr:ModchartSprite = cast (target.sprite, ModchartSprite);
		spr.playAnim(name, force);
		if(!spr.animOffsets.exists(name)) spr.updateHitbox();
	}
	
	final minZoom = 0.25;
	final maxZoom = 2;
	var holdingArrowsTime:Float = 0;
	var holdingArrowsElapsed:Float = 0;
	var holdingFrameTime:Float = 0;
	var holdingFrameElapsed:Float = 0;
	override function update(elapsed:Float)
	{
		super.update(elapsed);
		
		if(PsychUIInputText.focusOn != null) return;

		// ANIMATION SCROLLING
		if(target.animations.length > 1)
		{
			var changedAnim:Bool = false;
			if(FlxG.keys.justPressed.W && (changedAnim = true)) curAnim--;
			else if(FlxG.keys.justPressed.S && (changedAnim = true)) curAnim++;
			else if(FlxG.keys.justPressed.SPACE) changedAnim = true;

			if(changedAnim)
			{
				curAnim = FlxMath.wrap(curAnim, 0, target.animations.length-1);
				playAnim(target.animations[curAnim].anim, true);
				updateTextColors();
			}
		}

		var shiftMult:Float = 1;
		var ctrlMult:Float = 1;
		var shiftMultBig:Float = 1;
		if(FlxG.keys.pressed.SHIFT)
		{
			shiftMult = 4;
			shiftMultBig = 10;
		}
		if(FlxG.keys.pressed.CONTROL) ctrlMult = 0.25;

		// OFFSET
		if(target.sprite.animation.curAnim != null)
		{
			var spr:ModchartSprite = cast (target.sprite, ModchartSprite);
			var anim:String = spr.animation.curAnim.name;
			var changedOffset = false;
			var moveKeysP = [FlxG.keys.justPressed.LEFT, FlxG.keys.justPressed.RIGHT, FlxG.keys.justPressed.UP, FlxG.keys.justPressed.DOWN];
			var moveKeys = [FlxG.keys.pressed.LEFT, FlxG.keys.pressed.RIGHT, FlxG.keys.pressed.UP, FlxG.keys.pressed.DOWN];
			if(moveKeysP.contains(true))
			{
				if(spr.animOffsets.get(anim) != null)
				{
					spr.offset.x += ((moveKeysP[0] ? 1 : 0) - (moveKeysP[1] ? 1 : 0)) * shiftMultBig;
					spr.offset.y += ((moveKeysP[2] ? 1 : 0) - (moveKeysP[3] ? 1 : 0)) * shiftMultBig;
				}
				else spr.offset.x = spr.offset.y = 0;
				changedOffset = true;
			}
	
			if(moveKeys.contains(true))
			{
				holdingArrowsTime += elapsed;
				if(holdingArrowsTime > 0.6)
				{
					holdingArrowsElapsed += elapsed;
					while(holdingArrowsElapsed > (1/60))
					{
						if(spr.animOffsets.get(anim) != null)
						{
							spr.offset.x += ((moveKeys[0] ? 1 : 0) - (moveKeys[1] ? 1 : 0)) * shiftMultBig;
							spr.offset.y += ((moveKeys[2] ? 1 : 0) - (moveKeys[3] ? 1 : 0)) * shiftMultBig;
						}
						else spr.offset.x = spr.offset.y = 0;
						holdingArrowsElapsed -= (1/60);
						changedOffset = true;
					}
				}
			}
			else holdingArrowsTime = 0;
	
			if(FlxG.mouse.pressedRight && (FlxG.mouse.deltaScreenX != 0 || FlxG.mouse.deltaScreenY != 0))
			{
				spr.offset.x -= FlxG.mouse.deltaScreenX;
				spr.offset.y -= FlxG.mouse.deltaScreenY;
				changedOffset = true;
			}

			if (FlxG.keys.justPressed.R && FlxG.keys.pressed.CONTROL)
			{
				target.animations[curAnim].offsets = null;
				spr.animOffsets.remove(anim);
				spr.updateHitbox();
				animsTxtGroup.members[curAnim].text = '${anim}: No offsets';
			}
			
			if(changedOffset)
			{
				var offX = Math.round(spr.offset.x);
				var offY = Math.round(spr.offset.y);

				spr.addOffset(anim, offX, offY);
				target.animations[curAnim].offsets = [offX, offY];
				animsTxtGroup.members[curAnim].text = '${anim}: ${spr.animOffsets.get(anim)}';
			}
		}
		else
		{
			holdingArrowsTime = 0;
			holdingArrowsElapsed = 0;
		}

		// CAMERA CONTROLS
		var camX:Float = 0;
		var camY:Float = 0;
		var camMove:Float = elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.J) camX -= camMove;
		if (FlxG.keys.pressed.K) camY += camMove;
		if (FlxG.keys.pressed.L) camX += camMove;
		if (FlxG.keys.pressed.I) camY -= camMove;

		if(camX != 0 || camY != 0)
		{
			FlxG.camera.scroll.x += camX;
			FlxG.camera.scroll.y += camY;
		}

		var lastZoom = FlxG.camera.zoom;
		if(FlxG.keys.justPressed.R && !FlxG.keys.pressed.CONTROL)
			FlxG.camera.zoom = 0.5;
		else if (FlxG.keys.pressed.E && FlxG.camera.zoom < maxZoom)
			FlxG.camera.zoom = Math.min(maxZoom, FlxG.camera.zoom + elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);
		else if (FlxG.keys.pressed.Q && FlxG.camera.zoom > minZoom)
			FlxG.camera.zoom = Math.max(minZoom, FlxG.camera.zoom - elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);

		if(FlxG.keys.justPressed.ESCAPE)
		{
			persistentDraw = true;
			close();
		}
	}
}
