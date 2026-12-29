package backend;

import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import openfl.display.BitmapData;
import openfl.geom.Matrix;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

// Versão reduzida (75% / 50%) de Sparrow (PNG+XML), PNG estático e Animate Atlas (spritemap).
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

	// contagem mostrada no começo da música
	public static var reduced:Int = 0;
	public static var skipped:Array<String> = [];

	public static function addSkipped(image:String)
		if(skipped.indexOf(image) < 0) skipped.push(image);

	static function path(key:String, extension:String):String
	{
		var result:String = Paths.getPath(Language.getFileTranslation('images/$key') + extension);
		#if sys
		// pastas de week vêm como "week2:assets/..."
		var colon:Int = result.indexOf(':');
		if(colon > 1 && !FileSystem.exists(result)) result = result.substr(colon + 1);
		#end
		return result;
	}

	public static function canUse(image:String):Bool
	{
		#if sys
		if(factor() >= 1 || image == null) return false;
		for (part in image.split(','))
		{
			var key:String = StringTools.trim(part);
			if(!FileSystem.exists(path(key, '.png')) || !FileSystem.exists(path(key, '.xml'))) return false;
		}
		return true;
		#else
		return false;
		#end
	}

	// imagens paradas (stages)
	public static function canUseStatic(image:String):Bool
	{
		#if sys
		return factor() < 1 && image != null && image.length > 0 && FileSystem.exists(path(image, '.png'));
		#else
		return false;
		#end
	}

	public static function loadStatic(image:String):FlxGraphic
	{
		#if sys
		try
		{
			var g:FlxGraphic = reduce(path(image, '.png'), factor());
			if(g != null) reduced++;
			return g;
		}
		catch(e:Dynamic)
		{
			trace('LowSprites: falha em $image: $e');
		}
		#end
		return null;
	}

	#if sys
	static function reduce(file:String, q:Float):FlxGraphic
	{
		var graphicKey:String = 'lowq${ClientPrefs.data.spriteQuality}:$file';
		var graphic:FlxGraphic = Paths.currentTrackedAssets.get(graphicKey);
		if(graphic != null)
		{
			Paths.localTrackedAssets.push(graphicKey);
			return graphic;
		}

		var source:BitmapData = BitmapData.fromFile(file);
		var small:BitmapData = new BitmapData(Math.ceil(source.width * q), Math.ceil(source.height * q), true, 0);
		var matrix:Matrix = new Matrix();
		matrix.scale(q, q);
		small.draw(source, matrix, null, null, null, true);
		source.dispose();
		return Paths.cacheBitmap(graphicKey, null, small);
	}
	#end

	// devolve null se algo falhar, e o jogo usa a imagem original
	public static function load(image:String):FlxAtlasFrames
	{
		var keys:Array<String> = image.split(',');
		var first:FlxAtlasFrames = loadOne(keys[0]);
		if(first == null || keys.length == 1) return first;

		var all:FlxAtlasFrames = new FlxAtlasFrames(first.parent);
		all.addAtlas(first, true);
		for (i in 1...keys.length)
		{
			var extra:FlxAtlasFrames = loadOne(keys[i]);
			if(extra == null) return null;
			all.addAtlas(extra, true);
		}
		return all;
	}

	static function loadOne(image:String):FlxAtlasFrames
	{
		#if sys
		try
		{
			var key:String = StringTools.trim(image);
			var q:Float = factor();
			var graphic:FlxGraphic = reduce(path(key, '.png'), q);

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
			reduced++;
			return FlxAtlasFrames.fromSparrow(graphic, xml.toString());
		}
		catch(e:Dynamic)
			trace('LowSprites: falha em $image: $e');
		#end
		return null;
	}


	// --- Animate Atlas (ex.: spraycanAtlas do weekend1) ---

	public static function canUseAtlas(folder:String):Bool
	{
		#if sys
		if(factor() >= 1 || folder == null) return false;
		for (i in 0...10)
		{
			var st:String = (i == 0) ? '' : '$i';
			var png:String = path('$folder/spritemap$st', '.png');
			var json:String = path('$folder/spritemap$st', '.json');
			if(FileSystem.exists(png) && FileSystem.exists(json)) return true;
		}
		return false;
		#else
		return false;
		#end
	}

	/**
	 * Devolve graphic reduzido + spritemap JSON com coordenadas escaladas.
	 * animationJson fica intacto (só tempos/símbolos).
	 * Se falhar, devolve null e o Paths usa o atlas original.
	 */
	public static function loadAtlas(folder:String):Null<{graphic:FlxGraphic, spriteJson:String, animationJson:String, imageKey:String}>
	{
		#if sys
		if(factor() >= 1) return null;
		try
		{
			var q:Float = factor();
			var imageKey:String = null;
			var jsonPath:String = null;
			var pngPath:String = null;

			for (i in 0...10)
			{
				var st:String = (i == 0) ? '' : '$i';
				var tryPng:String = path('$folder/spritemap$st', '.png');
				var tryJson:String = path('$folder/spritemap$st', '.json');
				if(FileSystem.exists(tryPng) && FileSystem.exists(tryJson))
				{
					pngPath = tryPng;
					jsonPath = tryJson;
					imageKey = '$folder/spritemap$st';
					break;
				}
			}
			if(pngPath == null) return null;

			var graphic:FlxGraphic = reduce(pngPath, q);
			if(graphic == null) return null;

			var raw:String = File.getContent(jsonPath);
			// remove BOM se tiver
			if(StringTools.startsWith(raw, '\uFEFF')) raw = raw.substr(1);
			var data:Dynamic = haxe.Json.parse(raw);

			scaleAtlasJson(data, q);

			var animPath:String = path('$folder/Animation', '.json');
			var animationJson:String = FileSystem.exists(animPath) ? File.getContent(animPath) : null;

			reduced++;
			return {
				graphic: graphic,
				spriteJson: haxe.Json.stringify(data),
				animationJson: animationJson,
				imageKey: imageKey
			};
		}
		catch(e:Dynamic)
		{
			trace('LowSprites atlas: falha em $folder: $e');
		}
		#end
		return null;
	}

	#if sys
	static function scaleAtlasJson(data:Dynamic, q:Float)
	{
		if(data == null) return;

		// formato Adobe Animate: ATLAS.SPRITES[].SPRITE {x,y,w,h}
		var atlas:Dynamic = Reflect.field(data, 'ATLAS');
		if(atlas != null)
		{
			var sprites:Array<Dynamic> = Reflect.field(atlas, 'SPRITES');
			if(sprites != null)
				for (entry in sprites)
				{
					var sp:Dynamic = Reflect.field(entry, 'SPRITE');
					if(sp == null) sp = entry;
					scaleRect(sp, q);
				}
		}

		// meta.size
		var meta:Dynamic = Reflect.field(data, 'meta');
		if(meta != null)
		{
			var size:Dynamic = Reflect.field(meta, 'size');
			if(size != null)
			{
				if(Reflect.hasField(size, 'w')) Reflect.setField(size, 'w', Math.max(1, Math.round(numField(size, 'w') * q)));
				if(Reflect.hasField(size, 'h')) Reflect.setField(size, 'h', Math.max(1, Math.round(numField(size, 'h') * q)));
				if(Reflect.hasField(size, 'width')) Reflect.setField(size, 'width', Math.max(1, Math.round(numField(size, 'width') * q)));
				if(Reflect.hasField(size, 'height')) Reflect.setField(size, 'height', Math.max(1, Math.round(numField(size, 'height') * q)));
			}
		}
	}

	static function scaleRect(sp:Dynamic, q:Float)
	{
		for (name in ['x', 'y', 'w', 'h', 'width', 'height', 'frameX', 'frameY', 'frameWidth', 'frameHeight'])
			if(Reflect.hasField(sp, name))
			{
				var v:Float = numField(sp, name) * q;
				var rounded:Int = Math.round(v);
				if(rounded < 1 && (name == 'w' || name == 'h' || name == 'width' || name == 'height' || name == 'frameWidth' || name == 'frameHeight'))
					rounded = 1;
				Reflect.setField(sp, name, rounded);
			}
	}

	static function numField(obj:Dynamic, name:String):Float
	{
		var v:Dynamic = Reflect.field(obj, name);
		if(v == null) return 0;
		if(Std.isOfType(v, Float) || Std.isOfType(v, Int)) return v;
		var p:Float = Std.parseFloat(Std.string(v));
		return Math.isNaN(p) ? 0 : p;
	}
	#end

}
