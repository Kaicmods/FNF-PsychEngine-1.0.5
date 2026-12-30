package objects;

import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.util.FlxSpriteUtil;

// Pecas visuais usadas pelos menus de opcoes e conquistas
class MenuFX
{
	// xadrez suave que desliza na diagonal (parado em Low Quality)
	public static function grid():FlxBackdrop
	{
		var grid:FlxBackdrop = new FlxBackdrop(FlxGridOverlay.createGrid(80, 80, 160, 160, true, 0x14FFFFFF, 0x00FFFFFF));
		grid.scrollFactor.set();
		if(!ClientPrefs.data.lowQuality) grid.velocity.set(24, 24);
		return grid;
	}

	// painel de cantos arredondados
	public static function panel(x:Float, y:Float, width:Int, height:Int, color:FlxColor = 0xB0101020):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite(x, y).makeGraphic(width, height, FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRoundRect(spr, 0, 0, width, height, 28, 28, color);
		spr.scrollFactor.set();
		spr.antialiasing = ClientPrefs.data.antialiasing;
		return spr;
	}

	// suavizacao igual em qualquer FPS
	public static inline function ease(elapsed:Float, speed:Float = 12):Float
		return 1 - Math.exp(-elapsed * speed);
}
