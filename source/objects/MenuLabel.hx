package objects;

// Nome do menu escrito letra por letra com a fonte do FNF (letras em mainmenu/menu_letters)
class MenuLabel extends FlxTypedGroup<FlxSprite>
{
	static inline var SIZE:Float = 0.65; // tamanho das letras (1 = original)

	public var selected:Bool = false;
	var homes:Array<Float> = [];
	var baseY:Float;
	var time:Float = 0;
	var delay:Float;

	public function new(text:String, centerX:Float, y:Float, delay:Float = 0)
	{
		super();
		this.delay = delay;
		baseY = y;

		var x:Float = 0;
		var positions:Array<Float> = [];
		for (i in 0...text.length)
		{
			var char:String = text.charAt(i).toLowerCase();
			if(char == ' ')
			{
				x += 18 * SIZE;
				continue;
			}
			var letter:FlxSprite = new FlxSprite();
			letter.frames = Paths.getSparrowAtlas('mainmenu/menu_letters');
			letter.animation.addByNames('letter', ['u' + char.charCodeAt(0)], 1, false);
			letter.animation.play('letter');
			letter.antialiasing = ClientPrefs.data.antialiasing;
			letter.scrollFactor.set();
			letter.scale.set(SIZE, SIZE);
			letter.updateHitbox();
			letter.alpha = 0;
			add(letter);
			positions.push(x);
			x += (letter.frameWidth - 16) * SIZE; // as letras se encostam, como no logo
		}

		// centraliza sobre o ícone sem sair da tela
		var left:Float = Math.max(8, Math.min(FlxG.width - x - 16, centerX - x / 2));
		for (position in positions)
			homes.push(left + position);
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		// só aparece com o mouse em cima; ao sair, o tempo zera e a animação repete
		visible = selected;
		time = selected ? time + elapsed : 0;
		for (i => letter in members)
		{
			// cada letra pula para o lugar, uma depois da outra
			var t:Float = FlxMath.bound((time - delay - i * 0.045) / 0.35, 0, 1);
			var back:Float = 1 + 2.7 * Math.pow(t - 1, 3) + 1.7 * Math.pow(t - 1, 2);
			letter.alpha = Math.min(1, t * 2);
			letter.x = homes[i];
			letter.y = baseY + (1 - back) * 40 + (selected && t >= 1 ? Math.sin(time * 7 - i * 0.6) * 5 * SIZE : 0);
		}
	}
}
