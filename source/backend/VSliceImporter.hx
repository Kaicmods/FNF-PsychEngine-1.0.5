package backend;

#if sys
import sys.FileSystem;
import sys.io.File;
#end
import haxe.Json;

// Converte um mod V-Slice seguindo as contas do próprio jogo:
// posição pelos pés, offsets * escala, câmera em pontos do mundo, variações e dificuldades.
@:access(backend.ModImporter)
class VSliceImporter
{
	#if sys
	static var root:String;

	// posições padrão: V-Slice (mainStage) e Psych, por papel
	static var vsPos:Map<String, Array<Float>> = ['bf' => [989.5, 885], 'dad' => [335, 885], 'gf' => [751.5, 787]];
	static var psychPos:Map<String, Array<Float>> = ['bf' => [770, 100], 'dad' => [100, 100], 'gf' => [400, 130]];
	static var vsCam:Map<String, Array<Float>> = ['bf' => [-100, -100], 'dad' => [150, -100], 'gf' => [0, 0]];

	public static function isVSlice(path:String):Bool
		return FileSystem.exists('$path/_polymod_meta.json') || FileSystem.exists('$path/data/songs');

	public static function run(path:String, mod:String)
	{
		root = path;
		var groups:Map<String, Array<Array<Dynamic>>> = [];

		for (id in ModImporter.folders('$root/data/songs'))
		{
			var base:String = '$root/data/songs/$id';
			if(!FileSystem.exists('$base/$id-metadata.json')) continue;

			var variations:Array<String> = [''];
			ModImporter.attempt(id, function()
			{
				var play:Dynamic = read('$base/$id-metadata.json').playData;
				if(play != null && play.songVariations != null)
					variations = variations.concat((play.songVariations : Array<String>));
			});
			// variações que existem em arquivo mas não estão listadas
			for (file in FileSystem.readDirectory(base))
				if(StringTools.startsWith(file, '$id-chart-') && StringTools.endsWith(file, '.json'))
				{
					var name:String = file.substring('$id-chart-'.length, file.length - 5);
					if(variations.indexOf(name) < 0) variations.push(name);
				}

			for (variation in variations)
				ModImporter.attempt('$id $variation', function() song(id, variation, groups));
		}

		// stages que nenhuma música usa (para o editor)
		for (file in ModImporter.files('$root/data/stages'))
			if(StringTools.endsWith(file, '.json'))
				ModImporter.attempt(file, function() stage(ModImporter.baseName(file)));

		weeks(mod, groups);
	}

	static function read(path:String):Dynamic
	{
		var text:String = File.getContent(path);
		return tjson.TJSON.parse(text.substring(text.indexOf('{'), text.lastIndexOf('}') + 1));
	}

	static function num(value:Dynamic, fallback:Float):Float
		return ModImporter.num(value, fallback);

	static function point(value:Dynamic, fallback:Array<Float>):Array<Float>
		return value == null ? fallback : [num(value[0], fallback[0]), num(value[1], fallback[1])];

	static function write(path:String, data:Dynamic)
	{
		ModImporter.makeDirs(path.substr(0, path.lastIndexOf('/')));
		File.saveContent(path, Std.isOfType(data, String) ? data : Json.stringify(data));
	}

	// ---------- stages ----------
	static function builtinStage(id:String):String
	{
		var names:Map<String, String> = ['mainStage' => 'stage', 'spookyMansion' => 'spooky', 'phillyTrain' => 'philly',
			'limoRide' => 'limo', 'mallXmas' => 'mall', 'mallEvil' => 'mallEvil', 'school' => 'school',
			'schoolEvil' => 'schoolEvil', 'tankmanBattlefield' => 'tank', 'phillyStreets' => 'phillyStreets'];
		var key:String = StringTools.replace(id, 'Erect', '');
		return names.exists(key) ? names.get(key) : 'stage';
	}

	// devolve os dados do stage e escreve o JSON do Psych
	static function stage(id:String):{name:String, custom:Bool, data:Dynamic}
	{
		var path:String = '$root/data/stages/$id.json';
		if(!FileSystem.exists(path)) return {name: builtinStage(id), custom: false, data: null};

		var data:Dynamic = read(path);
		var chars:Dynamic = data.characters;
		var list:Array<{z:Float, object:Dynamic}> = [];
		var index:Int = 0;
		var frontZ:Float = 0; // zIndex do personagem mais à frente
		for (char in ['gf', 'dad', 'bf'])
		{
			var info:Dynamic = chars == null ? null : Reflect.field(chars, char);
			if(info != null) frontZ = Math.max(frontZ, num(info.zIndex, 0));
		}
		for (prop in (data.props : Array<Dynamic>))
		{
			var asset:String = prop.assetPath;
			if(asset == null) continue;
			var square:Bool = asset.charAt(0) == '#';
			if(!square) asset = ModImporter.image(root, asset, data.directory);

			var animations:Array<Dynamic> = [];
			if(prop.animations != null)
				for (anim in (prop.animations : Array<Dynamic>))
					animations.push({anim: anim.name, name: anim.prefix, fps: Std.int(num(anim.frameRate, 24)),
						animType: anim.animType == null ? 'framelabel' : anim.animType,
						loop: anim.looped == true || num(prop.danceEvery, 0) > 0,
						indices: anim.frameIndices == null ? [] : anim.frameIndices, offsets: point(anim.offsets, [0, 0])});

			var scale:Array<Float> = Std.isOfType(prop.scale, Array) ? point(prop.scale, [1, 1])
				: [num(prop.scale, 1), num(prop.scale, 1)];
			// atlas é desenhado a partir do ponto de registro: compensa para usar o canto como o V-Slice
			var x:Float = prop.position[0], y:Float = prop.position[1];
			if(!square && animations.length > 0)
			{
				var idleName:String = animations[0].name;
				for (anim in animations)
					if(anim.anim == prop.startingAnimation) idleName = anim.name;
				for (folder in ['$root/images', 'assets/shared/images'])
				{
					var box:Array<Float> = AtlasTools.bounds('$folder/$asset', idleName);
					if(box == null) continue;
					x -= box[0] * scale[0];
					y -= box[1] * scale[1];
					break;
				}
			}
			var object:Dynamic = {
				type: square ? 'square' : (animations.length > 0 ? 'animatedSprite' : 'sprite'),
				name: (prop.name == null ? 'prop' : prop.name) + '_' + (index++),
				x: x, y: y, image: square ? null : asset, scale: scale,
				scroll: point(prop.scroll, [1, 1]), alpha: num(prop.alpha, 1), angle: num(prop.angle, 0),
				color: square ? asset.substr(1) : 'FFFFFF', filters: 3, flipX: prop.flipX == true, flipY: prop.flipY == true,
				antialiasing: prop.isPixel != true, animations: animations,
				firstAnimation: prop.startingAnimation != null ? prop.startingAnimation : (animations.length > 0 ? animations[0].anim : null)
			};
			// cobertura lisa na frente dos personagens (preta, vermelha...): no V-Slice quem mostra/esconde
			// é um script .hxc, que o Psych não roda. Começa invisível (o Lua ainda pode mostrar).
			if(num(prop.zIndex, 0) > frontZ && num(prop.alpha, 1) >= 0.9 && isCover(square, asset, scale, animations.length > 0))
			{
				object.alpha = 0;
				object.vsCover = true; // um script .hxc pode voltar a mostrar
				trace('VSlice: cobertura escondida no stage $id: ${object.name}');
			}
			list.push({z: num(prop.zIndex, 0), object: object});
		}

		var positions:Map<String, Array<Float>> = [];
		for (entry in [['gf', 'gf'], ['dad', 'dad'], ['bf', 'boyfriend']])
		{
			var info:Dynamic = Reflect.field(chars, entry[0]);
			positions.set(entry[0], point(info == null ? null : info.position, vsPos.get(entry[0])));
			list.push({z: info == null ? 0 : num(info.zIndex, 0), object: {type: entry[1]}});
		}
		list.sort(function(a, b) return Reflect.compare(a.z, b.z));

		write('$root/stages/$id.json', {
			directory: '', defaultZoom: num(data.cameraZoom, 1), isPixelStage: false, stageUI: 'normal',
			boyfriend: positions.get('bf'), girlfriend: positions.get('gf'), opponent: positions.get('dad'),
			hide_girlfriend: chars.gf == null, camera_boyfriend: [0, 0], camera_opponent: [0, 0], camera_girlfriend: [0, 0],
			camera_speed: num(data.cameraSpeed, 1), objects: [for (item in list) item.object]
		});
		return {name: id, custom: true, data: data};
	}

	// imagem (ou quadrado) de uma cor só, opaca e do tamanho da tela
	static function isCover(square:Bool, asset:String, scale:Array<Float>, animated:Bool):Bool
	{
		if(square) return Math.abs(scale[0]) >= 1000 && Math.abs(scale[1]) >= 600;
		if(animated) return false;

		for (folder in ['$root/images', 'assets/shared/images'])
		{
			if(!FileSystem.exists('$folder/$asset.png')) continue;

			var bitmap:openfl.display.BitmapData = openfl.display.BitmapData.fromFile('$folder/$asset.png');
			if(bitmap == null) return false;

			var cover:Bool = bitmap.width * Math.abs(scale[0]) >= 1280 && bitmap.height * Math.abs(scale[1]) >= 720;
			var first:Int = bitmap.getPixel32(0, 0);
			// confere uma grade de 33x33 pontos
			for (i in 0...33)
			{
				if(!cover) break;
				for (j in 0...33)
				{
					var color:Int = bitmap.getPixel32(Std.int((bitmap.width - 1) * i / 32), Std.int((bitmap.height - 1) * j / 32));
					if((color >>> 24) < 230 || Math.abs(((color >> 16) & 0xFF) - ((first >> 16) & 0xFF)) > 12
						|| Math.abs(((color >> 8) & 0xFF) - ((first >> 8) & 0xFF)) > 12 || Math.abs((color & 0xFF) - (first & 0xFF)) > 12)
					{
						cover = false;
						break;
					}
				}
			}
			bitmap.dispose();
			return cover;
		}
		return false;
	}

	// ---------- personagens ----------
	static function frameSize(image:String, prefix:String, folders:Array<String>):Array<Float>
	{
		for (folder in folders)
		{
			var xml:String = '$folder/$image.xml';
			if(FileSystem.exists(xml))
			{
				var size:Array<Float> = ModImporter.frameSize(xml, prefix);
				if(size != null) return size;
			}
			var txt:String = '$folder/$image.txt'; // packer: "nome = x y largura altura"
			if(FileSystem.exists(txt))
			{
				var parts:Array<String> = StringTools.trim(File.getContent(txt).split('\n')[0].split('=')[1]).split(' ');
				return [Std.parseFloat(parts[2]), Std.parseFloat(parts[3])];
			}
		}
		return [400, 500];
	}

	// cria o personagem do Psych para este papel/stage e devolve o nome e o ponto de câmera
	static function character(id:String, role:String, stageInfo:{name:String, custom:Bool, data:Dynamic}):{name:String, focus:Array<Float>, icon:String}
	{
		var stageChar:Dynamic = stageInfo.custom ? Reflect.field(stageInfo.data.characters, role) : null;
		var feet:Array<Float> = point(stageChar == null ? null : stageChar.position, vsPos.get(role));
		var stageCam:Array<Float> = point(stageChar == null ? null : stageChar.cameraOffsets, vsCam.get(role));
		var stageScale:Float = stageChar == null ? 1 : num(stageChar.scale, 1);

		var source:String = '$root/data/characters/$id.json';
		if(!FileSystem.exists(source)) return baseCharacter(id, role, stageInfo.custom, feet, stageCam);

		var data:Dynamic = read(source);
		var scale:Float = num(data.scale, 1) * stageScale;
		var global:Array<Float> = point(data.offsets, [0, 0]);
		var camera:Array<Float> = point(data.cameraOffsets, [0, 0]);

		var images:Array<String> = [ModImporter.image(root, data.assetPath, null)];
		var animations:Array<Dynamic> = [];
		var idle:String = null;
		for (anim in (data.animations : Array<Dynamic>))
		{
			if(anim.assetPath != null)
			{
				var extra:String = ModImporter.image(root, anim.assetPath, null);
				if(images.indexOf(extra) < 0) images.push(extra);
			}
			if(anim.name == data.startingAnimation || (idle == null && (anim.name == 'idle' || anim.name == 'danceLeft')))
				idle = anim.prefix;
			var offset:Array<Float> = point(anim.offsets, [0, 0]);
			animations.push({anim: anim.name, name: anim.prefix, fps: Std.int(num(anim.frameRate, 24)), loop: anim.looped == true,
				animType: anim.animType == null ? 'framelabel' : anim.animType,
				indices: anim.frameIndices == null ? [] : anim.frameIndices, offsets: [offset[0] * scale, offset[1] * scale]});
		}

		var box:Array<Float> = null;
		for (folder in ['$root/images', 'assets/shared/images'])
			if(box == null) box = AtlasTools.bounds('$folder/${images[0]}', idle);

		var size:Array<Float> = box != null ? [box[2], box[3]] : frameSize(images[0], idle, ['$root/images', 'assets/shared/images']);
		var position:Array<Float> = [-size[0] / 2 + global[0] * (1 + scale), -size[1] * (scale + 1) / 2 + global[1] * (1 + scale)];
		if(box != null) // atlas: pés no centro de baixo, contando a partir do ponto de registro
			position = [-(box[0] + box[2] / 2) * scale + global[0] * (1 + scale), -(box[1] + box[3]) * scale + global[1] * (1 + scale)];
		var name:String = id;
		if(!stageInfo.custom) // nos stages do Psych a posição é relativa ao ponto do Psych
		{
			position = [position[0] + vsPos[role][0] - psychPos[role][0], position[1] + vsPos[role][1] - psychPos[role][1]];
			name += '-vs$role';
		}
		if(stageScale != 1) name += '-x' + Std.int(stageScale * 100);

		var icon:String = data.healthIcon != null && data.healthIcon.id != null ? data.healthIcon.id : id;
		ModImporter.image(root, 'icons/icon-$icon', null);
		write('$root/characters/$name.json', {
			animations: animations, image: images.join(','), scale: scale, sing_duration: num(data.singTime, 8),
			healthicon: icon, position: position, camera_position: [0, 0], flip_x: data.flipX == true,
			no_antialiasing: data.isPixel == true, healthbar_colors: role == 'bf' ? [49, 176, 209] : (role == 'gf' ? [165, 0, 77] : [175, 102, 206]),
			vocals_file: null, _editor_isPlayer: role == 'bf'
		});

		// câmera do V-Slice: centro do personagem + ajustes dele + ajustes do stage
		var focus:Array<Float> = [feet[0] + global[0] + camera[0] + stageCam[0],
			feet[1] + global[1] - size[1] * scale / 2 + camera[1] + stageCam[1]];
		return {name: name, focus: focus, icon: icon};
	}

	// personagem do jogo base: usa o do Psych
	static function baseCharacter(id:String, role:String, custom:Bool, feet:Array<Float>, stageCam:Array<Float>):{name:String, focus:Array<Float>, icon:String}
	{
		var name:String = id;
		if(!FileSystem.exists('assets/shared/characters/$name.json'))
			name = id.indexOf('-') > 0 ? id.substr(0, id.indexOf('-')) : id;
		if(!FileSystem.exists('assets/shared/characters/$name.json'))
			name = role == 'bf' ? 'bf' : (role == 'gf' ? 'gf' : 'dad');

		var file:String = 'assets/shared/characters/$name.json';
		var height:Float = 400;
		var icon:String = name;
		if(FileSystem.exists(file))
		{
			var data:Dynamic = read(file);
			var scale:Float = num(data.scale, 1);
			var size:Array<Float> = frameSize((data.image : String).split(',')[0], null, ['assets/shared/images']);
			height = size[1] * scale;
			icon = data.healthicon;
			if(custom) // no stage do mod, posiciona pelos pés
			{
				data.position = [-size[0] / 2, -size[1] * (scale + 1) / 2];
				name += '-vsmod';
				write('$root/characters/$name.json', data);
			}
		}
		return {name: name, focus: [feet[0] + stageCam[0], feet[1] - height / 2 + stageCam[1]], icon: icon};
	}

	// ---------- músicas ----------
	static function song(id:String, variation:String, groups:Map<String, Array<Array<Dynamic>>>)
	{
		var suffix:String = variation == '' ? '' : '-$variation';
		var base:String = '$root/data/songs/$id';
		if(!FileSystem.exists('$base/$id-chart$suffix.json')) return;

		var chart:Dynamic = read('$base/$id-chart$suffix.json');
		var meta:Dynamic = read('$base/$id-metadata$suffix.json');
		var play:Dynamic = meta.playData;
		var chars:Dynamic = play.characters;
		var name:String = ModImporter.format(id + suffix);

		var stageInfo = stage(play.stage == null ? 'mainStage' : play.stage);
		var player = character(chars.player, 'bf', stageInfo);
		var opponent = character(chars.opponent, 'dad', stageInfo);
		var hasGf:Bool = chars.girlfriend != null && chars.girlfriend != '';
		var girlfriend = hasGf ? character(chars.girlfriend, 'gf', stageInfo) : null;
		var targets:Array<Dynamic> = [player, opponent, girlfriend];

		// scripts .hxc trocam para outros personagens do mod: converte todos e guarda os nomes
		if(FileSystem.exists('$root/scripts') && FileSystem.exists('$root/data/characters'))
		{
			var names:Dynamic = {};
			Reflect.setField(names, chars.player, player.name);
			Reflect.setField(names, chars.opponent, opponent.name);
			var dads:Array<String> = []; // quem os eventos colocam no lugar do oponente
			for (event in ((chart.events == null ? [] : chart.events) : Array<Dynamic>))
				if(event.v != null && Reflect.field(event.v, 'a') == 'dad') dads.push(Reflect.field(event.v, 'b'));

			for (file in ModImporter.files('$root/data/characters'))
			{
				if(!StringTools.endsWith(file, '.json')) continue;
				var other:String = ModImporter.baseName(file);
				if(Reflect.hasField(names, other)) continue;
				ModImporter.attempt(other, function()
				{
					var role:String = dads.indexOf(other) < 0 && other.indexOf('bf') >= 0 ? 'bf' : 'dad';
					Reflect.setField(names, other, character(other, role, stageInfo).name);
				});
			}
			write('$root/data/$name/vslice-characters.json', names);
		}

		var events:Array<Array<Dynamic>> = [];
		var focus:Array<{time:Float, mustHit:Bool}> = [];
		var first:Array<Float> = null;
		var bpms:Array<Array<Float>> = [for (c in (meta.timeChanges : Array<Dynamic>)) [num(c.t, 0), num(c.bpm, 100)]];
		bpms.sort(function(a, b) return Reflect.compare(a[0], b[0]));
		var step:Float = 15 / bpms[0][1];

		var list:Array<Dynamic> = chart.events == null ? [] : chart.events;
		list.sort(function(a:Dynamic, b:Dynamic) return Reflect.compare(num(a.t, 0), num(b.t, 0)));
		for (event in list)
		{
			var value:Dynamic = event.v;
			var time:Float = num(event.t, 0);
			switch((event.e : String))
			{
				case 'FocusCamera':
					var simple:Bool = value == null || Std.isOfType(value, Int) || Std.isOfType(value, Float);
					var target:Int = Std.int(num(simple ? value : Reflect.field(value, 'char'), 0));
					var x:Float = simple ? 0 : num(value.x, 0);
					var y:Float = simple ? 0 : num(value.y, 0);
					// stage do jogo base: deixa o Psych mirar no personagem (as coordenadas são outras)
					if(!stageInfo.custom)
					{
						if(target < 0 || target > 2 || targets[target] == null) continue;
						focus.push({time: time, mustHit: target == 0});
						ModImporter.addEvent(root, events, time, 'Focus Camera', ['boyfriend', 'dad', 'gf'][target], '');
						continue;
					}
					if(target >= 0 && target <= 2)
					{
						if(targets[target] == null) continue;
						x += targets[target].focus[0];
						y += targets[target].focus[1];
					}
					if(first == null) first = [x, y];
					focus.push({time: time, mustHit: target == 0});
					ModImporter.addEvent(root, events, time, 'Camera Follow Pos', Std.string(Math.round(x)), Std.string(Math.round(y)));
				case 'ZoomCamera':
					var direct:Bool = value.mode == null || value.mode == 'direct';
					var seconds:Float = value.ease == 'INSTANT' ? 0 : num(value.duration, 4) * step;
					ModImporter.addEvent(root, events, time, 'Zoom Camera',
						(direct ? 'direct:' : 'stage:') + num(value.zoom, 1), Std.string(seconds));
				case 'PlayAnimation':
					var who:String = switch(Std.string(value.target))
					{
						case 'bf' | 'boyfriend' | 'player': 'bf';
						case 'gf' | 'girlfriend': 'gf';
						default: 'dad';
					}
					ModImporter.addEvent(root, events, time, 'Play Animation', Std.string(value.anim), who);
				case 'ScrollSpeed':
					ModImporter.addEvent(root, events, time, 'Change Scroll Speed', Std.string(num(value.scroll, 1)),
						Std.string(num(value.duration, 4) * step));
				case 'SetCameraBop':
					// intensity + frequency → Camera Follow strength approx
					ModImporter.addEvent(root, events, time, 'Camera Follow Pos', '', '');
					ModImporter.addEvent(root, events, time, 'Set Camera Bop',
						Std.string(num(Reflect.field(value, 'intensity'), 1)),
						Std.string(num(Reflect.field(value, 'rate'), 1)));
				case 'SetHealthIcon':
					var charId:String = value == null ? '' : Std.string(Reflect.field(value, 'char') == null ? Reflect.field(value, 'character') : Reflect.field(value, 'char'));
					var iconId:String = value == null ? '' : Std.string(Reflect.field(value, 'id') == null ? Reflect.field(value, 'icon') : Reflect.field(value, 'id'));
					ModImporter.addEvent(root, events, time, 'Change Icon', charId, iconId);
				case 'ChangeCharacter' | 'SetCharacter':
					var slot:String = 'dad';
					var next:String = '';
					if(value != null)
					{
						var target:String = Std.string(Reflect.field(value, 'target') == null ? Reflect.field(value, 'char') : Reflect.field(value, 'target'));
						next = Std.string(Reflect.field(value, 'character') == null ? Reflect.field(value, 'id') : Reflect.field(value, 'character'));
						slot = switch(target)
						{
							case 'bf' | 'boyfriend' | 'player' | '0': 'bf';
							case 'gf' | 'girlfriend' | '2': 'gf';
							default: 'dad';
						}
					}
					ModImporter.addEvent(root, events, time, 'Change Character', slot, next);
				case 'FlashCamera' | 'Flash':
					ModImporter.addEvent(root, events, time, 'Add Camera Zoom', '0.015', '0.03');
					ModImporter.addEvent(root, events, time, 'Screen Flash',
						Std.string(num(value == null ? null : Reflect.field(value, 'duration'), 0.5)),
						value == null || Reflect.field(value, 'color') == null ? 'FFFFFF' : Std.string(Reflect.field(value, 'color')));
				case 'FadeCamera' | 'Fade':
					ModImporter.addEvent(root, events, time, 'Camera Fade',
						Std.string(num(value == null ? null : Reflect.field(value, 'duration'), 1)),
						value == null || Reflect.field(value, 'color') == null ? '000000' : Std.string(Reflect.field(value, 'color')));
				case 'SetProperty' | 'PropertyTween':
					if(value != null)
						ModImporter.addEvent(root, events, time, event.e,
							Std.string(Reflect.field(value, 'property') == null ? Reflect.field(value, 'key') : Reflect.field(value, 'property')),
							Std.string(Reflect.field(value, 'value') == null ? Reflect.field(value, 'to') : Reflect.field(value, 'value')));
				case 'PlaySound' | 'Sound':
					if(value != null)
						ModImporter.addEvent(root, events, time, 'Play Sound',
							Std.string(Reflect.field(value, 'sound') == null ? Reflect.field(value, 'path') : Reflect.field(value, 'sound')),
							Std.string(num(Reflect.field(value, 'volume'), 1)));
				default:
					if(value != null && Reflect.hasField(value, 'v1'))
						ModImporter.addEvent(root, events, time, event.e, Std.string(value.v1), value.v2 == null ? '' : Std.string(value.v2));
					else
						ModImporter.addEvent(root, events, time, event.e, value == null ? '' : Json.stringify(value), '');
			}
		}
		if(first == null) first = opponent.focus;
		events = ModImporter.sorted(events);

		// câmera certa desde o começo e GF só quando existe
		var lua:String = 'function onCreatePost()\n'
			+ (!stageInfo.custom ? '' : "  setProperty('isCameraOnForcedPos', true)\n"
			+ '  setProperty(\'camFollow.x\', ${Math.round(first[0])})\n  setProperty(\'camFollow.y\', ${Math.round(first[1])})\n'
			+ '  setProperty(\'camGame.scroll.x\', ${Math.round(first[0])} - screenWidth / 2)\n'
			+ '  setProperty(\'camGame.scroll.y\', ${Math.round(first[1])} - screenHeight / 2)\n')
			+ (hasGf ? '' : "  setProperty('gf.visible', false)\n") + 'end\n';
		write('$root/data/$name/vslice-inicio.lua', lua);
		if(FileSystem.exists('$root/data/$name/importado-sem-gf.lua'))
			FileSystem.deleteFile('$root/data/$name/importado-sem-gf.lua');

		// áudio
		var audio:String = '$root/songs/$id';
		var target:String = '$root/songs/$name';
		var hasVoices:Bool = false;
		if(FileSystem.exists(audio))
		{
			ModImporter.makeDirs(target);
			var instrumental:String = chars.instrumental == null ? '' : chars.instrumental;
			if(instrumental != '' && FileSystem.exists('$audio/Inst-$instrumental.ogg'))
				ModImporter.copy('$audio/Inst-$instrumental.ogg', '$target/Inst.ogg');
			else
				ModImporter.copy('$audio/Inst$suffix.ogg', '$target/Inst.ogg');
			ModImporter.copy('$audio/Inst.ogg', '$target/Inst.ogg');

			for (side in [{id: (chars.player : String), list: chars.playerVocals, file: 'Voices-Player'},
				{id: (chars.opponent : String), list: chars.opponentVocals, file: 'Voices-Opponent'}])
			{
				var voice:String = side.list != null && side.list.length > 0 ? side.list[0] : side.id;
				while(voice != null)
				{
					var found:String = '$audio/Voices-$voice$suffix.ogg';
					if(FileSystem.exists(found))
					{
						ModImporter.copy(found, '$target/${side.file}.ogg');
						hasVoices = true;
						break;
					}
					voice = voice.lastIndexOf('-') > 0 ? voice.substr(0, voice.lastIndexOf('-')) : null;
				}
			}
			if(FileSystem.exists('$audio/Voices$suffix.ogg'))
			{
				ModImporter.copy('$audio/Voices$suffix.ogg', '$target/Voices.ogg');
				hasVoices = true;
			}
		}

		// uma dificuldade por arquivo
		var order:Array<String> = ['easy', 'normal', 'hard', 'erect', 'nightmare'];
		var difficulties:Array<String> = Reflect.fields(chart.notes);
		difficulties.sort(function(a, b)
		{
			var x:Int = order.indexOf(a), y:Int = order.indexOf(b);
			return (x < 0 ? 9 : x) - (y < 0 ? 9 : y);
		});
		for (difficulty in difficulties)
		{
			var notes:Array<Array<Dynamic>> = [];
			for (note in (Reflect.field(chart.notes, difficulty) : Array<Dynamic>))
			{
				var column:Int = Std.int(num(note.d, -1));
				if(column < 0 || column > 7) continue;
				var item:Array<Dynamic> = [num(note.t, 0), column, num(note.l, 0), ModImporter.noteType(root, note.k)];
				notes.push(item);
			}
			var speed:Dynamic = chart.scrollSpeed == null ? null : Reflect.field(chart.scrollSpeed, difficulty);
			if(speed == null && chart.scrollSpeed != null) speed = Reflect.field(chart.scrollSpeed, 'default');

			write('$root/data/$name/$name${difficulty == 'normal' ? '' : '-' + difficulty}.json', {
				format: 'psych_v1', song: name, notes: sections(notes, bpms, focus), events: events, needsVoices: hasVoices,
				offset: 0, bpm: bpms[0][1], speed: num(speed, 1.5), player1: player.name, player2: opponent.name,
				gfVersion: hasGf ? girlfriend.name : 'gf', stage: stageInfo.name
			});
		}

		var key:String = difficulties.join(',');
		if(!groups.exists(key)) groups.set(key, []);
		var entry:Array<Dynamic> = [name, opponent.icon, [146, 113, 253]];
		groups.get(key).push(entry);
	}

	static function sections(notes:Array<Array<Dynamic>>, bpms:Array<Array<Float>>, focus:Array<{time:Float, mustHit:Bool}>):Array<Dynamic>
	{
		notes.sort(function(a, b) return Reflect.compare((a[0] : Float), (b[0] : Float)));
		var result:Array<Dynamic> = [];
		var time:Float = 0;
		var bpm:Float = bpms[0][1];
		var last:Float = notes.length > 0 ? notes[notes.length - 1][0] : 0;
		var note:Int = 0, change:Int = 0, camera:Int = 0;
		var mustHit:Bool = false;

		while(time <= last || result.length == 0)
		{
			var changed:Bool = false;
			while(change < bpms.length && bpms[change][0] <= time + 10)
			{
				var next:Float = bpms[change++][1];
				if(next > 0 && next != bpm)
				{
					bpm = next;
					changed = true;
				}
			}
			var end:Float = time + 240000 / bpm;
			while(camera < focus.length && focus[camera].time < time + 120000 / bpm)
				mustHit = focus[camera++].mustHit;

			var inside:Array<Dynamic> = [];
			while(note < notes.length && (notes[note][0] : Float) < end - 1)
				inside.push(notes[note++]);
			result.push({sectionNotes: inside, mustHitSection: mustHit, sectionBeats: 4, bpm: bpm, changeBPM: changed});
			time = end;
		}
		return result;
	}

	// ---------- semanas: uma para cada conjunto de dificuldades ----------
	static function weeks(mod:String, groups:Map<String, Array<Array<Dynamic>>>)
	{
		if(!FileSystem.exists('$root/weeks')) FileSystem.createDirectory('$root/weeks');
		for (file in FileSystem.readDirectory('$root/weeks'))
			if(StringTools.startsWith(file, 'imported-') || StringTools.startsWith(file, 'vslice-'))
				FileSystem.deleteFile('$root/weeks/$file');

		var index:Int = 0;
		for (key => songs in groups)
		{
			var names:Array<String> = [for (d in key.split(',')) d.charAt(0).toUpperCase() + d.substr(1)];
			write('$root/weeks/vslice-${ModImporter.format(mod)}-${index++}.json', {
				songs: songs, weekCharacters: ['', 'bf', 'gf'], weekBackground: 'stage', weekBefore: '', storyName: '',
				weekName: mod, freeplayColor: [146, 113, 253], startUnlocked: true, hiddenUntilUnlocked: false,
				hideStoryMode: true, hideFreeplay: false, difficulties: names.join(', ')
			});
		}
	}
	#end
}
