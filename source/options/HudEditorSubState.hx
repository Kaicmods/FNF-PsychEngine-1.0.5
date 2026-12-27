package options;

// Arraste a barra de vida, a pontuação e a barra de tempo
class HudEditorSubState extends MusicBeatSubstate
{
	var boxes:Array<FlxSprite> = [];
	var labels:Array<FlxText> = [];
	var homes:Array<Array<Float>>;
	var dragging:Int = -1;
	var grabX:Float = 0;
	var grabY:Float = 0;

	public function new()
	{
		super();
		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF15122B));

		var down:Bool = ClientPrefs.data.downScroll;
		var healthY:Float = FlxG.height * (!down ? 0.89 : 0.11);
		homes = [[340, healthY], [240, healthY + 40], [440, down ? FlxG.height - 44 : 19]];
		var sizes:Array<Array<Int>> = [[600, 24], [800, 28], [400, 32]];
		var names:Array<String> = [Language.getPhrase('hud_health', 'HEALTH BAR + ICONS'), Language.getPhrase('hud_score', 'SCORE'), Language.getPhrase('hud_time', 'TIME BAR')];
		var saved:Array<Float> = ClientPrefs.data.hudOffsets;

		for (i in 0...3)
		{
			var box:FlxSprite = new FlxSprite(homes[i][0] + saved[i * 2], homes[i][1] + saved[i * 2 + 1]).makeGraphic(sizes[i][0], sizes[i][1], 0xFF7C5CFF);
			boxes.push(box);
			add(box);
			var label:FlxText = new FlxText(box.x, box.y, sizes[i][0], names[i], 20);
			label.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER);
			labels.push(label);
			add(label);
		}

		var help:FlxText = new FlxText(0, FlxG.height / 2, FlxG.width, Language.getPhrase('hud_help', 'Drag the boxes with the mouse\nRESET: default   BACK: save'), 26);
		help.setFormat(Paths.font('vcr.ttf'), 26, FlxColor.WHITE, CENTER);
		add(help);
		FlxG.mouse.visible = true;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if(FlxG.mouse.justPressed)
			for (i => box in boxes)
				if(FlxG.mouse.screenX >= box.x && FlxG.mouse.screenX <= box.x + box.width
					&& FlxG.mouse.screenY >= box.y && FlxG.mouse.screenY <= box.y + box.height)
				{
					dragging = i;
					grabX = FlxG.mouse.screenX - box.x;
					grabY = FlxG.mouse.screenY - box.y;
				}
		if(!FlxG.mouse.pressed) dragging = -1;
		if(dragging >= 0) boxes[dragging].setPosition(FlxG.mouse.screenX - grabX, FlxG.mouse.screenY - grabY);

		if(controls.RESET)
			for (i => box in boxes) box.setPosition(homes[i][0], homes[i][1]);
		for (i => box in boxes) labels[i].setPosition(box.x, box.y);

		if(controls.BACK)
		{
			var result:Array<Float> = [];
			for (i => box in boxes)
			{
				result.push(box.x - homes[i][0]);
				result.push(box.y - homes[i][1]);
			}
			ClientPrefs.data.hudOffsets = result;
			ClientPrefs.saveSettings();
			FlxG.mouse.visible = false;
			FlxG.sound.play(Paths.sound('cancelMenu'));
			close();
		}
	}
}
