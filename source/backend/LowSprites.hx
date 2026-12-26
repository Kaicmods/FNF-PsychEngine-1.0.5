package backend;

import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import openfl.display.BitmapData;
import openfl.geom.Matrix;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

// Versão reduzida (75% / 50%) das imagens de personagens com XML (Sparrow).
class LowSprites
{
	public static function factor():Float
	{
		return switch(ClientPrefs.data.spriteQuality)
		{
			case '75%': 0.75;
			case '50%': 0.5;
			default: 1;
		}
	}

	static function path(key:String, extension:String):String
		return Paths.getPath(Language.getFileTranslation('images/$key') + extension);

	public static function canUse(image:String):Bool
	{
		#if sys
		if(factor() >= 1 || image == null || image.indexOf(',') >= 0) return false;
		var key:String = StringTools.trim(image);
		return FileSystem.exists(path(key, '.png')) && FileSystem.exists(path(key, '.xml'));
		#else
		return false;
		#end
	}

	// devolve null se algo falhar, e o jogo usa a imagem original
	public static function load(image:String):FlxAtlasFrames
	{
		#if sys
		try
		{
			var key:String = StringTools.trim(image);
			var q:Float = factor();
			var file:String = path(key, '.png');
			var graphicKey:String = 'lowq${ClientPrefs.data.spriteQuality}:$file';

			var graphic:FlxGraphic = Paths.currentTrackedAssets.get(graphicKey);
			if(graphic != null)
				Paths.localTrackedAssets.push(graphicKey);
			else
			{
				var source:BitmapData = BitmapData.fromFile(file);
				var small:BitmapData = new BitmapData(Math.ceil(source.width * q), Math.ceil(source.height * q), true, 0);
				var matrix:Matrix = new Matrix();
				matrix.scale(q, q);
				small.draw(source, matrix, null, null, null, true);
				source.dispose();
				graphic = Paths.cacheBitmap(graphicKey, null, small);
			}

			var xml:Xml = Xml.parse(File.getContent(path(key, '.xml')));
			for (node in xml.firstElement().elements())
				for (name in ['x', 'y', 'width', 'height', 'frameX', 'frameY', 'frameWidth', 'frameHeight'])
				{
					var value:String = node.get(name);
					if(value == null) continue;
					var result:Int = Math.round(Std.parseFloat(value) * q);
					if(result < 1 && StringTools.endsWith(name.toLowerCase(), 'th')) result = 1; // width
					if(result < 1 && StringTools.endsWith(name.toLowerCase(), 'ht')) result = 1; // height
					node.set(name, Std.string(result));
				}
			return FlxAtlasFrames.fromSparrow(graphic, xml.toString());
		}
		catch(e:Dynamic)
			trace('LowSprites: falha em $image: $e');
		#end
		return null;
	}
}
