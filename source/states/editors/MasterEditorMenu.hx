package states.editors;

import backend.WeekData;

import objects.Character;

import states.MainMenuState;
import states.FreeplayState;

class MasterEditorMenu extends MusicBeatState
{
	var options:Array<String> = [
		'Chart Editor',
		'Character Editor',
		'Stage Editor',
		'Week Editor',
		'Menu Character Editor',
		'Dialogue Editor',
		'Note Splash Editor'
	];
	// mesma ordem da lista acima
	var colors:Array<FlxColor> = [0xFF4FC3F7, 0xFFFF8A65, 0xFF81C784, 0xFFFFD54F, 0xFFBA68C8, 0xFFE55777, 0xFF4DD0C4];
	var descriptions:Array<String> = [
		'Monte as notas e os eventos de cada musica.',
		'Ajuste animacoes, offsets e o icone dos personagens.',
		'Posicione os objetos e a camera dos cenarios.',
		'Crie semanas: musicas, fundo e personagens do menu.',
		'Configure os personagens que aparecem no Story Mode.',
		'Escreva os dialogos. Aperte F2 la dentro para editar os retratos.',
		'Configure o efeito que aparece na seta ao acertar a nota.'
	];
	var cards:Array<FlxSprite> = [];
	var strips:Array<FlxSprite> = [];
	var names:Array<FlxText> = [];
	var previewBand:FlxSprite;
	var previewName:FlxText;
	var previewDesc:FlxText;
	var intro:Float = 0;
	var keys:Array<flixel.input.keyboard.FlxKey> = [ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN];

	private var directories:Array<String> = [null];

	private static var curSelected:Int = 0; // lembra o ultimo editor usado
	private var curDirectory = 0;
	private var directoryTxt:FlxText;

	override function create()
	{
		FlxG.camera.bgColor = FlxColor.BLACK;
		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("No menu de editores", null);
		#end

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.scrollFactor.set();
		bg.color = 0xFF353535;
		add(bg);

		var grid = new flixel.addons.display.FlxBackdrop(flixel.addons.display.FlxGridOverlay.createGrid(80, 80, 160, 160, true, 0x18FFFFFF, 0x0));
		grid.velocity.set(20, 20);
		add(grid);

		box(0, 0, FlxG.width, 84, 0xE6101018);
		box(0, 84, FlxG.width, 4, 0xFFFFD500);
		label(50, 18, 600, 'EDITORES', 48, 0xFFFFD500);
		label(FlxG.width - 650, 34, 600, '1-7 abrir direto   ENTER abrir   ESC voltar', 20, FlxColor.WHITE).alignment = RIGHT;

		for (i in 0...options.length)
		{
			cards.push(box(50, 112 + i * 76, 500, 64, 0xFF1B1B26));
			strips.push(box(50, 112 + i * 76, 10, 64, colors[i]));
			names.push(label(80, 128 + i * 76, 460, options[i], 30, FlxColor.WHITE));
		}

		for (i in 0...options.length) // numero do atalho em cada cartao
		{
			var number:FlxText = label(470, 132 + i * 76, 60, '' + (i + 1), 24, FlxColor.WHITE);
			number.alpha = 0.5;
		}

		box(610, 112, 620, 520, 0xE61B1B26);
		previewBand = box(610, 112, 620, 190, FlxColor.WHITE);
		previewName = label(640, 162, 560, '', 52, 0xFF101018);
		previewName.alignment = CENTER;
		previewDesc = label(650, 350, 540, '', 30, FlxColor.WHITE);
		previewDesc.alignment = CENTER;

		#if MODS_ALLOWED
		var textBG:FlxSprite = new FlxSprite(0, FlxG.height - 42).makeGraphic(FlxG.width, 42, 0xFF000000);
		textBG.alpha = 0.6;
		add(textBG);

		directoryTxt = new FlxText(textBG.x, textBG.y + 4, FlxG.width, '', 32);
		directoryTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
		directoryTxt.scrollFactor.set();
		add(directoryTxt);
		
		for (folder in Mods.getModDirectories())
		{
			directories.push(folder);
		}

		var found:Int = directories.indexOf(Mods.currentModDirectory);
		if(found > -1) curDirectory = found;
		changeDirectory();
		#end
		changeSelection();

		FlxG.mouse.visible = true;
		super.create();
	}

	override function update(elapsed:Float)
	{
		if (controls.UI_UP_P)
		{
			changeSelection(-1);
		}
		if (controls.UI_DOWN_P)
		{
			changeSelection(1);
		}
		#if MODS_ALLOWED
		if(controls.UI_LEFT_P)
		{
			changeDirectory(-1);
		}
		if(controls.UI_RIGHT_P)
		{
			changeDirectory(1);
		}
		#end

		if (controls.BACK)
		{
			MusicBeatState.switchState(new MainMenuState());
		}

		// mouse: passar por cima seleciona, clicar abre
		var clicked:Bool = false;
		for (i => card in cards)
		{
			if(!FlxG.mouse.overlaps(card)) continue;
			if((FlxG.mouse.deltaScreenX != 0 || FlxG.mouse.deltaScreenY != 0 || FlxG.mouse.justPressed) && i != curSelected)
				changeSelection(i - curSelected);
			if(FlxG.mouse.justPressed) clicked = true;
		}

		for (i => key in keys)
		{
			if(!FlxG.keys.anyJustPressed([key])) continue;
			changeSelection(i - curSelected);
			clicked = true;
		}

		if (controls.ACCEPT || clicked)
		{
			switch(options[curSelected]) {
				case 'Chart Editor'://felt it would be cool maybe
					LoadingState.loadAndSwitchState(new ChartingState(), false);
				case 'Character Editor':
					LoadingState.loadAndSwitchState(new CharacterEditorState(Character.DEFAULT_CHARACTER, false));
				case 'Stage Editor':
					LoadingState.loadAndSwitchState(new StageEditorState());
				case 'Week Editor':
					MusicBeatState.switchState(new WeekEditorState());
				case 'Menu Character Editor':
					MusicBeatState.switchState(new MenuCharacterEditorState());
				case 'Dialogue Editor':
					LoadingState.loadAndSwitchState(new DialogueEditorState(), false);
				case 'Note Splash Editor':
					MusicBeatState.switchState(new NoteSplashEditorState());
			}
			FlxG.sound.music.volume = 0;
			FreeplayState.destroyFreeplayVocals();
		}
		
		// entrada em cascata e destaque do item escolhido
		intro += elapsed;
		var ease:Float = 1 - Math.exp(-elapsed * 14);
		for (i => card in cards)
		{
			if(intro < i * 0.05) { card.x = strips[i].x = -520; names[i].x = -490; continue; }
			var selected:Bool = i == curSelected;
			card.x = FlxMath.lerp(card.x, selected ? 74 : 50, ease);
			card.color = selected ? colors[i] : 0xFF1B1B26;
			names[i].color = selected ? 0xFF101018 : FlxColor.WHITE;
			card.alpha = selected ? 1 : 0.8;
			strips[i].x = card.x;
			names[i].x = card.x + 30;
			card.scale.y = FlxMath.lerp(card.scale.y, 1, ease);
		}
		// o painel volta para o lugar depois do "empurrao"
		previewName.y = FlxMath.lerp(previewName.y, 162, ease);
		previewDesc.y = FlxMath.lerp(previewDesc.y, 350, ease);
		previewName.alpha = previewDesc.alpha = FlxMath.lerp(previewName.alpha, 1, ease);
		super.update(elapsed);
	}

	function box(x:Float, y:Float, w:Int, h:Int, color:FlxColor):FlxSprite
	{
		// branco tingido, para a cor poder mudar depois
		var sprite:FlxSprite = new FlxSprite(x, y).makeGraphic(w, h, FlxColor.WHITE);
		sprite.color = color;
		sprite.alpha = color.alphaFloat;
		add(sprite);
		return sprite;
	}

	function label(x:Float, y:Float, w:Float, text:String, size:Int, color:FlxColor):FlxText
	{
		var txt:FlxText = new FlxText(x, y, w, text, size);
		txt.setFormat(Paths.font("vcr.ttf"), size, color, LEFT);
		add(txt);
		return txt;
	}

	function changeSelection(change:Int = 0)
	{
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		curSelected = FlxMath.wrap(curSelected + change, 0, options.length - 1);

		previewBand.color = colors[curSelected];
		previewName.text = options[curSelected];
		previewDesc.text = descriptions[curSelected];

		if(change != 0)
		{
			// descendo: texto vem de baixo; subindo: vem de cima
			var push:Int = change > 0 ? 50 : -50;
			previewName.y = 162 + push;
			previewDesc.y = 350 + push;
			previewName.alpha = previewDesc.alpha = 0;
			cards[curSelected].scale.y = 1.25;
		}
	}

	#if MODS_ALLOWED
	function changeDirectory(change:Int = 0)
	{
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

		curDirectory += change;

		if(curDirectory < 0)
			curDirectory = directories.length - 1;
		if(curDirectory >= directories.length)
			curDirectory = 0;
	
		WeekData.setDirectoryFromWeek();
		if(directories[curDirectory] == null || directories[curDirectory].length < 1)
			directoryTxt.text = '< No Mod Directory Loaded >';
		else
		{
			Mods.currentModDirectory = directories[curDirectory];
			directoryTxt.text = '< Loaded Mod Directory: ' + Mods.currentModDirectory + ' >';
		}
		directoryTxt.text = directoryTxt.text.toUpperCase();
	}
	#end
}