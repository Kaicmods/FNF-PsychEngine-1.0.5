package states.editors.content;

import flash.geom.Rectangle;
import flixel.util.FlxDestroyUtil;
import states.editors.content.MetaNote;

// Mapa da música inteira: densidade de notas (player à esquerda, oponente à direita),
// eventos, marcadores e posição atual
class ChartingSongMap extends FlxSprite
{
	public var progress:Float = 0;
	public var playerCount:Int = 0;
	public var opponentCount:Int = 0;
	public var peakNps:Int = 0;

	var playhead:FlxSprite;
	var _fillRect:Rectangle = new Rectangle();

	public function new(x:Float, y:Float, wid:Int, hei:Int)
	{
		super(x, y);
		makeGraphic(wid, hei, FlxColor.BLACK, true);
		scrollFactor.set();

		playhead = new FlxSprite().makeGraphic(wid + 8, 2, FlxColor.WHITE);
		playhead.scrollFactor.set();
	}

	function fill(fx:Float, fy:Float, wid:Float, hei:Float, color:FlxColor)
	{
		_fillRect.setTo(fx, fy, wid, hei);
		pixels.fillRect(_fillRect, color);
	}

	public function rebuild(notes:Array<MetaNote>, events:Array<EventMetaNote>, bookmarks:Array<Float>, duration:Float)
	{
		var wid:Int = pixels.width;
		var hei:Int = pixels.height;
		fill(0, 0, wid, hei, 0xFF151515);
		playerCount = opponentCount = peakNps = 0;

		if(duration > 0)
		{
			var rows:Int = Std.int(hei / 3);
			var player:Array<Int> = [for (i in 0...rows) 0];
			var opponent:Array<Int> = [for (i in 0...rows) 0];
			var times:Array<Float> = [];
			var most:Int = 1;
			for (note in notes)
			{
				if(note == null) continue;
				var row:Int = Std.int(FlxMath.bound(note.strumTime / duration * rows, 0, rows - 1));
				var side:Array<Int> = note.mustPress ? player : opponent;
				side[row]++;
				if(side[row] > most) most = side[row];

				if(note.mustPress)
				{
					playerCount++;
					times.push(note.strumTime);
				}
				else opponentCount++;
			}

			times.sort((a:Float, b:Float) -> a < b ? -1 : (a > b ? 1 : 0));
			var first:Int = 0;
			for (i => time in times)
			{
				while(time - times[first] >= 1000) first++;
				if(i - first + 1 > peakNps) peakNps = i - first + 1;
			}

			var half:Float = wid / 2;
			for (row in 0...rows)
			{
				if(player[row] > 0)
				{
					var len:Float = Math.max(2, half * player[row] / most);
					fill(half - len, row * 3, len, 2, 0xFF31B0FF);
				}
				if(opponent[row] > 0)
					fill(half, row * 3, Math.max(2, half * opponent[row] / most), 2, 0xFFFF4F6E);
			}

			for (event in events)
				if(event != null)
					fill(0, event.strumTime / duration * (hei - 2), 3, 2, FlxColor.YELLOW);

			for (time in bookmarks)
				fill(0, time / duration * (hei - 2), wid, 2, FlxColor.LIME);
		}
		dirty = true;
	}

	override function draw()
	{
		super.draw();
		playhead.cameras = cameras;
		playhead.x = x - 4;
		playhead.y = y + FlxMath.bound(progress, 0, 1) * (height - 2);
		playhead.draw();
	}

	override function destroy()
	{
		playhead = FlxDestroyUtil.destroy(playhead);
		super.destroy();
	}
}
