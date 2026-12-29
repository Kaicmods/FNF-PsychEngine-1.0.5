package objects;

class MenuItem extends FlxSprite
{
	public var targetY:Float = 0;

	public function new(x:Float, y:Float, weekName:String = '')
	{
		super(x, y);
		var week = backend.WeekData.weeksLoaded.get(weekName);
		var key:String = (week != null && week.titleImage != null) ? week.titleImage : 'storymenu/' + weekName;
		if(Paths.fileExists('images/$key.png', IMAGE))
			loadGraphic(Paths.image(key));
		else // sem imagem de título: escreve o nome da week
		{
			var text:FlxText = new FlxText(0, 0, 0, (week != null && week.storyName != null && week.storyName.length > 0 ? week.storyName : weekName).toUpperCase());
			text.setFormat(Paths.font('vcr.ttf'), 64, FlxColor.WHITE);
			text.drawFrame(true);
			loadGraphic(text.pixels.clone());
			text.destroy();
		}
		antialiasing = ClientPrefs.data.antialiasing;
		//trace('Test added: ' + WeekData.getWeekNumber(weekNum) + ' (' + weekNum + ')');
	}

	public var isFlashing(default, set):Bool = false;
	private var _flashingElapsed:Float = 0;
	final _flashColor = 0xFF33FFFF;
	final flashes_ps:Int = 6;

	public function set_isFlashing(value:Bool = true):Bool
	{
		isFlashing = value;
		_flashingElapsed = 0;
		color = (isFlashing) ? _flashColor : FlxColor.WHITE;
		return isFlashing;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (isFlashing)
		{
			_flashingElapsed += elapsed;
			color = (Math.floor(_flashingElapsed * FlxG.updateFramerate * flashes_ps) % 2 == 0) ? _flashColor : FlxColor.WHITE;
		}
	}
}
