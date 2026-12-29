package backend;

#if sys
import sys.FileSystem;
import sys.io.File;
#end

// Texture atlas (Adobe Animate): animações por frame label/símbolo e medida dos quadros.
class AtlasTools
{
	#if flxanimate
	// este atlas tem a animação (como frame label ou símbolo)?
	public static function has(atlas:FlxAnimate, name:String):Bool
	{
		if(atlas.anim.symbolDictionary == null || atlas.anim.stageInstance == null) return false;
		var timeline = atlas.anim.symbolDictionary.get(atlas.anim.stageInstance.symbol.name);
		return atlas.anim.symbolDictionary.exists(name) || (timeline != null && timeline.getFrameLabel(name) != null);
	}

	public static function addAnim(atlas:FlxAnimate, anim:String, name:String, indices:Array<Int>, fps:Float, loop:Bool, ?type:String)
	{
		if(atlas.anim.symbolDictionary == null || atlas.anim.stageInstance == null) return; // atlas não carregou

		var root:String = atlas.anim.stageInstance.symbol.name;
		var timeline = atlas.anim.symbolDictionary.get(root);
		var label = timeline == null ? null : timeline.getFrameLabel(name);
		var hasIndices:Bool = indices != null && indices.length > 0;

		if(label != null && (type == 'framelabel' || !atlas.anim.symbolDictionary.exists(name)))
		{
			var frames:Array<Int> = label.getFrameIndices();
			if(hasIndices) frames = [for (i in indices) if(i >= 0 && i < frames.length) frames[i]];
			atlas.anim.addBySymbolIndices(anim, root, frames, fps, loop);
		}
		else if(hasIndices)
			atlas.anim.addBySymbolIndices(anim, name, indices, fps, loop);
		else
			atlas.anim.addBySymbol(anim, name, fps, loop);
	}
	#end

	#if sys
	// retângulo [x, y, largura, altura] do primeiro quadro, em relação ao ponto de registro
	public static function bounds(folder:String, ?name:String, ?type:String):Array<Float>
	{
		if(!FileSystem.exists('$folder/Animation.json')) return null;

		var json:Dynamic = read('$folder/Animation.json');
		var main:Dynamic = get(json, 'AN', 'ANIMATION');
		var mainName:String = get(main, 'SN', 'SYMBOL_name');
		var symbols:Map<String, Dynamic> = [mainName => get(main, 'TL', 'TIMELINE')];

		var dictionary:Dynamic = get(json, 'SD', 'SYMBOL_DICTIONARY');
		if(dictionary != null)
			for (symbol in (get(dictionary, 'S', 'Symbols') : Array<Dynamic>))
				symbols.set(get(symbol, 'SN', 'SYMBOL_name'), get(symbol, 'TL', 'TIMELINE'));

		var sprites:Map<String, Array<Float>> = [];
		for (file in FileSystem.readDirectory(folder))
			if(StringTools.startsWith(file, 'spritemap') && StringTools.endsWith(file, '.json'))
				for (item in (read('$folder/$file').ATLAS.SPRITES : Array<Dynamic>))
				{
					var s:Dynamic = item.SPRITE;
					var w:Float = s.w, h:Float = s.h;
					sprites.set(s.name, s.rotated == true ? [h, w] : [w, h]);
				}

		// qual símbolo e quadro representam a animação parada
		var symbol:String = mainName;
		var frame:Int = 0;
		var label:Int = -1;
		if(name != null)
			for (layer in (get(symbols.get(mainName), 'L', 'LAYERS') : Array<Dynamic>))
				for (key in (get(layer, 'FR', 'Frames') : Array<Dynamic>))
					if(label < 0 && get(key, 'N', 'name') == name) label = get(key, 'I', 'index');

		if(label >= 0 && (type != 'symbol' || !symbols.exists(name))) frame = label;
		else if(name != null && symbols.exists(name)) symbol = name;

		var box:Array<Float> = [Math.POSITIVE_INFINITY, Math.POSITIVE_INFINITY, Math.NEGATIVE_INFINITY, Math.NEGATIVE_INFINITY];
		walk(symbols, sprites, symbol, frame, [1, 0, 0, 1, 0, 0], box, 0);
		if(box[0] > box[2]) return null;
		return [box[0], box[1], box[2] - box[0], box[3] - box[1]];
	}

	static function read(path:String):Dynamic
	{
		var text:String = File.getContent(path);
		return haxe.Json.parse(text.substring(text.indexOf('{'), text.lastIndexOf('}') + 1));
	}

	// o Animate exporta com chaves curtas ou longas
	static function get(object:Dynamic, short:String, long:String):Dynamic
		return Reflect.hasField(object, short) ? Reflect.field(object, short) : Reflect.field(object, long);

	static function matrix(element:Dynamic):Array<Float>
	{
		var m:Dynamic = get(element, 'MX', 'Matrix');
		if(m != null) return [for (i in 0...6) (m[i] : Float)];

		m = get(element, 'M3D', 'Matrix3D');
		if(m == null) return [1, 0, 0, 1, 0, 0];
		if(Std.isOfType(m, Array)) return [for (i in [0, 1, 4, 5, 12, 13]) (m[i] : Float)];
		return [m.m00, m.m01, m.m10, m.m11, m.m30, m.m31];
	}

	static function walk(symbols:Map<String, Dynamic>, sprites:Map<String, Array<Float>>, symbol:String, frame:Int,
		p:Array<Float>, box:Array<Float>, depth:Int)
	{
		var timeline:Dynamic = symbols.get(symbol);
		if(timeline == null || depth > 20) return;

		for (layer in (get(timeline, 'L', 'LAYERS') : Array<Dynamic>))
			for (key in (get(layer, 'FR', 'Frames') : Array<Dynamic>))
			{
				var start:Int = get(key, 'I', 'index');
				var duration:Int = get(key, 'DU', 'duration');
				if(frame < start || frame >= start + duration) continue;

				for (element in (get(key, 'E', 'elements') : Array<Dynamic>))
				{
					var sprite:Dynamic = get(element, 'ASI', 'ATLAS_SPRITE_instance');
					var child:Dynamic = sprite != null ? sprite : get(element, 'SI', 'SYMBOL_Instance');
					if(child == null) continue;

					var c:Array<Float> = matrix(child);
					var m:Array<Float> = [c[0] * p[0] + c[1] * p[2], c[0] * p[1] + c[1] * p[3],
						c[2] * p[0] + c[3] * p[2], c[2] * p[1] + c[3] * p[3],
						c[4] * p[0] + c[5] * p[2] + p[4], c[4] * p[1] + c[5] * p[3] + p[5]];

					if(sprite == null)
					{
						var first:Null<Int> = get(child, 'FF', 'firstFrame');
						walk(symbols, sprites, get(child, 'SN', 'SYMBOL_name'), first == null ? 0 : first, m, box, depth + 1);
						continue;
					}

					var size:Array<Float> = sprites.get(get(child, 'N', 'name'));
					if(size == null) continue;
					for (corner in [[0.0, 0.0], [size[0], 0.0], [0.0, size[1]], [size[0], size[1]]])
					{
						var x:Float = corner[0] * m[0] + corner[1] * m[2] + m[4];
						var y:Float = corner[0] * m[1] + corner[1] * m[3] + m[5];
						box[0] = Math.min(box[0], x);
						box[1] = Math.min(box[1], y);
						box[2] = Math.max(box[2], x);
						box[3] = Math.max(box[3], y);
					}
				}
			}
	}
	#end
}
