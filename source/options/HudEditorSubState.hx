package options;

import objects.Bar;
import objects.HealthIcon;
import objects.StrumNote;

// Prévia da tela do jogo: arraste as notas, a vida, a pontuação e o tempo
class HudEditorSubState extends MusicBeatSubstate
{
	// ordem salva: vida, pontuação, tempo, notas do oponente, suas notas
	var groups:Array<Array<FlxSprite>> = [];
	var frames:Array<FlxSprite> = [];
	var labels:Array<FlxText> = [];
	var offsets:Array<Float> = [];
	var areas:Array<Array<Float>> = []; // x, y, largura, altura na posição padrão
	var dragging:Int = -1;
	var lastX:Float = 0;
	var lastY:Float = 0;

	public function new()
	{
		super();
		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFF2A2440;
		add(bg);

		var saved:Array<Float> = ClientPrefs.data.hudOffsets;
		offsets = [for (i in 0...10) i < saved.length ? saved[i] : 0];

		var down:Bool = ClientPrefs.data.downScroll;
		var middle:Bool = ClientPrefs.data.middleScroll;
		var healthY:Float = FlxG.height * (!down ? 0.89 : 0.11);
		var timeY:Float = down ? FlxG.height - 44 : 19;
		var strumY:Float = down ? FlxG.height - 150 : 50;

		// barra de vida com os ícones
		var health:Bar = new Bar(0, healthY, 'healthBar', function() return 1, 0, 2);
		health.screenCenter(X);
		health.setColors(0xFFAF66CE, 0xFF31B0D1);
		var left:HealthIcon = new HealthIcon('dad', false);
		var right:HealthIcon = new HealthIcon('bf', true);
		left.setPosition(FlxG.width / 2 - 140, healthY - 75);
		right.setPosition(FlxG.width / 2 - 10, healthY - 75);
		addGroup([health, left, right], [health.x, healthY - 75, 600, 130], Language.getPhrase('hud_health', 'HEALTH BAR + ICONS'));

		var score:FlxText = sample(0, healthY + 40, FlxG.width, 'Score: 12345 | Misses: 0 | Rating: Sick! (99%)', 20);
		addGroup([score], [240, healthY + 40, 800, 28], Language.getPhrase('hud_score', 'SCORE'));

		var time:Bar = new Bar(0, timeY + 8, 'timeBar', function() return 0.4, 0, 1);
		time.screenCenter(X);
		var timeText:FlxText = sample(0, timeY, FlxG.width, '1:23', 32);
		addGroup([time, timeText], [time.x, timeY, 400, 36], Language.getPhrase('hud_time', 'TIME BAR'));

		for (player in 0...2)
		{
			var arrows:Array<FlxSprite> = [];
			var start:Float = 0;
			for (i in 0...4)
			{
				var x:Float = (middle ? -278 : 42) + 50 + 112 * i + FlxG.width / 2 * player;
				if(middle && player == 0) x += 310 + (i > 1 ? FlxG.width / 2 + 25 : 0);
				if(i == 0) start = x;
				var strum:StrumNote = new StrumNote(x, strumY, i, player);
				strum.playAnim('static');
				if(middle && player == 0) strum.alpha = 0.35;
				arrows.push(strum);
			}
			addGroup(arrows, [start, strumY, middle && player == 0 ? 900 : 448, 112],
				player == 0 ? Language.getPhrase('hud_opp', 'OPPONENT NOTES') : Language.getPhrase('hud_player', 'YOUR NOTES'));
		}

		var help:FlxText = sample(0, FlxG.height / 2 - 30, FlxG.width,
			Language.getPhrase('hud_help', 'Drag any item with the mouse\nRESET: default     BACK: save'), 26);
		add(help);

		// aplica o que já estava salvo
		for (i in 0...groups.length) move(i, offsets[i * 2], offsets[i * 2 + 1]);
		FlxG.mouse.visible = true;
	}

	function sample(x:Float, y:Float, width:Float, value:String, size:Int):FlxText
	{
		var text:FlxText = new FlxText(x, y, width, value, size);
		text.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		return text;
	}

	function addGroup(sprites:Array<FlxSprite>, area:Array<Float>, name:String)
	{
		var frame:FlxSprite = new FlxSprite(area[0], area[1]).makeGraphic(Std.int(area[2]), Std.int(area[3]), 0xFFFFD500);
		frame.alpha = 0.15;
		add(frame);
		for (sprite in sprites) add(sprite);
		var label:FlxText = sample(area[0], area[1] + area[3] - 4, area[2], name, 14);
		label.color = 0xFFFFD500;
		add(label);

		groups.push(sprites);
		frames.push(frame);
		labels.push(label);
		areas.push(area);
	}

	function move(index:Int, x:Float, y:Float)
	{
		for (sprite in groups[index])
		{
			sprite.x += x;
			sprite.y += y;
		}
		frames[index].x += x;
		frames[index].y += y;
		labels[index].x += x;
		labels[index].y += y;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		var mouseX:Float = FlxG.mouse.screenX;
		var mouseY:Float = FlxG.mouse.screenY;

		if(FlxG.mouse.justPressed)
		{
			for (i => frame in frames)
				if(mouseX >= frame.x && mouseX <= frame.x + frame.width && mouseY >= frame.y && mouseY <= frame.y + frame.height)
					dragging = i;
			lastX = mouseX;
			lastY = mouseY;
		}
		if(!FlxG.mouse.pressed) dragging = -1;
		for (i => frame in frames) frame.alpha = i == dragging ? 0.4 : 0.15;

		if(dragging >= 0)
		{
			move(dragging, mouseX - lastX, mouseY - lastY);
			offsets[dragging * 2] += mouseX - lastX;
			offsets[dragging * 2 + 1] += mouseY - lastY;
			lastX = mouseX;
			lastY = mouseY;
		}

		if(controls.RESET)
			for (i in 0...groups.length)
			{
				move(i, -offsets[i * 2], -offsets[i * 2 + 1]);
				offsets[i * 2] = offsets[i * 2 + 1] = 0;
			}

		if(controls.BACK)
		{
			ClientPrefs.data.hudOffsets = offsets;
			ClientPrefs.saveSettings();
			FlxG.mouse.visible = false;
			FlxG.sound.play(Paths.sound('cancelMenu'));
			close();
		}
	}
}
