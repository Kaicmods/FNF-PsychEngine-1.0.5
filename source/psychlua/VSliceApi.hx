package psychlua;

#if HSCRIPT_ALLOWED
import flixel.FlxBasic;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import objects.Character;
import states.PlayState;

// Objetos com os nomes do V-Slice, ligados ao PlayState do Psych.

@:keep
class VSprite extends FlxSprite
{
	public var zIndex:Int = 0;

	public static function create(x:Float, y:Float, key:String):VSprite
	{
		var sprite:VSprite = new VSprite(x, y);
		sprite.loadGraphic(backend.Paths.image(key));
		return sprite;
	}

	public static function createSparrow(x:Float, y:Float, key:String):VSprite
	{
		var sprite:VSprite = new VSprite(x, y);
		sprite.frames = backend.Paths.getSparrowAtlas(key);
		return sprite;
	}

	public function makeSolidColor(width:Float, height:Float, color:Int):VSprite
	{
		makeGraphic(1, 1, color);
		scale.set(width, height);
		updateHitbox();
		return this;
	}
}

@:keep
class VText extends flixel.text.FlxText
{
	public var zIndex:Int = 0;
}

// sons de game over / pausa com sufixo, como no V-Slice
@:keep
class VGameOver
{
	public var blueBallSuffix(default, set):String = '';
	public var musicSuffix(default, set):String = '';
	public var instance(get, never):Dynamic;
	public function new() {}

	function get_instance():Dynamic return substates.GameOverSubstate.instance;

	function set_blueBallSuffix(value:String):String
	{
		var key:String = 'gameplay/gameover/fnf_loss_sfx$value';
		if(backend.Paths.fileExists('sounds/$key.ogg', SOUND)) substates.GameOverSubstate.deathSoundName = key;
		return blueBallSuffix = value;
	}

	function set_musicSuffix(value:String):String
	{
		var loop:String = 'gameplay/gameover/gameOver$value';
		var end:String = 'gameplay/gameover/gameOverEnd$value';
		if(backend.Paths.fileExists('music/$loop.ogg', MUSIC)) substates.GameOverSubstate.loopSoundName = loop;
		if(backend.Paths.fileExists('music/$end.ogg', MUSIC)) substates.GameOverSubstate.endSoundName = end;
		return musicSuffix = value;
	}
}

@:keep
class VFrames
{
	// liga a função do script ao callback de quadro, sem apagar o que já existia
	public static function add(target:Dynamic, callback:Dynamic)
	{
		if(target == null) return;
		var sprite:FlxSprite = Std.isOfType(target, VCharacter) ? (cast target : VCharacter).sprite : cast target;
		if(sprite == null || sprite.animation == null) return;
		var previous:Dynamic = Reflect.getProperty(sprite.animation, 'callback');
		Reflect.setProperty(sprite.animation, 'callback', function(name:String, number:Int, index:Int)
		{
			if(previous != null) previous(name, number, index);
			try Reflect.callMethod(null, callback, [name, number, index]) catch(e:Dynamic) {}
		});
	}
}

#if (!flash && sys)
// versão simplificada do DropShadowShader (luz de contorno) do V-Slice
@:keep
class VDropShadow extends flixel.addons.display.FlxRuntimeShader
{
	public var color(default, set):Int = 0xFFFFFFFF;
	public var angle(default, set):Float = 90;
	public var attachedSprite:Dynamic;

	public function new()
	{
		super('
			#pragma header
			uniform vec3 uColor;
			uniform float uAngle;
			uniform vec4 uBounds;
			uniform float uBrightness;
			uniform float uHue;
			uniform float uContrast;
			uniform float uSaturation;

			void main()
			{
				vec2 uv = openfl_TextureCoordv;
				vec4 color = flixel_texture2D(bitmap, uv);
				vec3 rgb = color.a > 0.0 ? color.rgb / color.a : color.rgb;
				float h = radians(uHue);
				vec3 axis = vec3(0.57735);
				rgb = rgb * cos(h) + cross(axis, rgb) * sin(h) + axis * dot(axis, rgb) * (1.0 - cos(h));
				rgb = mix(vec3(dot(rgb, vec3(0.299, 0.587, 0.114))), rgb, 1.0 + uSaturation / 100.0);
				rgb = (rgb - 0.5) * (1.0 + uContrast / 100.0) + 0.5 + uBrightness / 255.0;

				float a = radians(uAngle);
				vec2 next = uv + vec2(cos(a), -sin(a)) * 15.0 / openfl_TextureSize;
				float alpha = 0.0;
				if (next.x >= uBounds.x && next.y >= uBounds.y && next.x <= uBounds.z && next.y <= uBounds.w)
					alpha = flixel_texture2D(bitmap, next).a;
				rgb += uColor * (1.0 - alpha);
				gl_FragColor = vec4(clamp(rgb, 0.0, 1.0) * color.a, color.a);
			}
		');
		setFloatArray('uBounds', [0, 0, 1, 1]);
		setAdjustColor(0, 0, 0, 0);
		color = 0xFFFFFFFF;
		angle = 90;
	}

	public function setAdjustColor(brightness:Float, hue:Float, contrast:Float, saturation:Float)
	{
		setFloat('uBrightness', brightness);
		setFloat('uHue', hue);
		setFloat('uContrast', contrast);
		setFloat('uSaturation', saturation);
	}

	public function updateFrameInfo(frame:flixel.graphics.frames.FlxFrame)
	{
		if(frame == null || frame.parent == null) return;
		var w:Float = frame.parent.width;
		var h:Float = frame.parent.height;
		var rotated:Bool = Std.int(frame.angle) != 0;
		var fw:Float = rotated ? frame.frame.height : frame.frame.width;
		var fh:Float = rotated ? frame.frame.width : frame.frame.height;
		setFloatArray('uBounds', [frame.frame.x / w, frame.frame.y / h, (frame.frame.x + fw) / w, (frame.frame.y + fh) / h]);
	}

	function set_color(value:Int)
	{
		setFloatArray('uColor', [((value >> 16) & 0xFF) / 255, ((value >> 8) & 0xFF) / 255, (value & 0xFF) / 255]);
		return color = value;
	}

	function set_angle(value:Float)
	{
		setFloat('uAngle', value);
		return angle = value;
	}
}
#end

@:keep
class VBackdrop extends flixel.addons.display.FlxBackdrop
{
	public var zIndex:Int = 0;
}

// FlxTimer.wait / FlxTimer.loop das versões novas do Flixel
@:keep
class VTimer extends flixel.util.FlxTimer
{
	public static function wait(time:Float, done:Void->Void):flixel.util.FlxTimer
		return new flixel.util.FlxTimer().start(time, function(_) done());

	public static function loop(time:Float, done:Int->Void, loops:Int):flixel.util.FlxTimer
		return new flixel.util.FlxTimer().start(time, function(timer) done(timer.elapsedLoops), loops);
}

#if (!flash && sys)
// o ajuste de cor (matiz, saturação, brilho, contraste) dos stages do V-Slice
@:keep
class VAdjustColor extends flixel.addons.display.FlxRuntimeShader
{
	public var hue(default, set):Float = 0;
	public var saturation(default, set):Float = 0;
	public var brightness(default, set):Float = 0;
	public var contrast(default, set):Float = 0;

	public function new()
	{
		super('
			#pragma header
			uniform float uHue;
			uniform float uSaturation;
			uniform float uBrightness;
			uniform float uContrast;

			void main()
			{
				vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
				vec3 rgb = color.a > 0.0 ? color.rgb / color.a : color.rgb;
				float angle = radians(uHue);
				vec3 axis = vec3(0.57735);
				rgb = rgb * cos(angle) + cross(axis, rgb) * sin(angle) + axis * dot(axis, rgb) * (1.0 - cos(angle));
				float gray = dot(rgb, vec3(0.299, 0.587, 0.114));
				rgb = mix(vec3(gray), rgb, 1.0 + uSaturation / 100.0);
				rgb = (rgb - 0.5) * (1.0 + uContrast / 100.0) + 0.5 + uBrightness / 255.0;
				gl_FragColor = vec4(clamp(rgb, 0.0, 1.0) * color.a, color.a);
			}
		');
		hue = saturation = brightness = contrast = 0;
	}

	function set_hue(value:Float) { setFloat('uHue', value); return hue = value; }
	function set_saturation(value:Float) { setFloat('uSaturation', value); return saturation = value; }
	function set_brightness(value:Float) { setFloat('uBrightness', value); return brightness = value; }
	function set_contrast(value:Float) { setFloat('uContrast', value); return contrast = value; }
}
#end

@:keep
class VColor
{
	public static var BLACK:Int = 0xFF000000;
	public static var WHITE:Int = 0xFFFFFFFF;
	public static var RED:Int = 0xFFFF0000;
	public static var GREEN:Int = 0xFF008000;
	public static var BLUE:Int = 0xFF0000FF;
	public static var TRANSPARENT:Int = 0;

	public static function fromRGB(r:Int, g:Int, b:Int, a:Int = 255):Int
		return (a << 24) | (r << 16) | (g << 8) | b;
}

@:keep
class VMath
{
	public static function lerp(a:Float, b:Float, ratio:Float):Float return a + (b - a) * ratio;
	public static function bound(value:Float, min:Float, max:Float):Float return Math.max(min, Math.min(max, value));
	public static function fastSin(value:Float):Float return Math.sin(value);
	public static function fastCos(value:Float):Float return Math.cos(value);
}

@:keep
class VPoint
{
	public static function get(x:Float = 0, y:Float = 0):flixel.math.FlxPoint
	{
		var point = new flixel.math.FlxPoint();
		point.set(x, y);
		return point;
	}
}

@:keep
class VConductor
{
	public function new() {}
	public var songPosition(get, never):Float;
	public var bpm(get, never):Float;
	function get_songPosition() return backend.Conductor.songPosition;
	function get_bpm() return backend.Conductor.bpm;
}

@:keep
class VPlayState
{
	var play:PlayState;
	var added:Array<FlxSprite> = [];

	public var currentSong:Dynamic;
	public var currentStage:VStage;
	public var healthBar:VHealthBar;
	public var healthBarBG:Dynamic = null;
	public var opponentStrumline:VStrumline;
	public var playerStrumline:VStrumline;

	public var camGame(get, never):flixel.FlxCamera;
	public var camHUD(get, never):flixel.FlxCamera;
	public var camCutscene(get, never):flixel.FlxCamera;
	public var iconP1(get, never):Dynamic;
	public var iconP2(get, never):Dynamic;
	public var scoreText(get, never):Dynamic;
	public var health(get, set):Float;
	public var cameraBopMultiplier(get, set):Float;
	public var songScore(get, set):Int;
	public var songMisses(get, set):Int;
	public var combo(get, never):Int;
	public var defaultCamZoom(get, set):Float;
	public var paused(get, never):Bool;
	public var boyfriend(get, never):VCharacter;
	public var dad(get, never):VCharacter;
	public var gf(get, never):VCharacter;
	public var conductor:VConductor = new VConductor();
	public var songEvents:Array<Dynamic> = [];
	public var isChartingMode:Bool = false;
	public var comboPopUps:Dynamic = {offsets: [0, 0]};
	public var currentVariation:String = 'default';
	public var cameraFollowPoint(get, never):Dynamic;
	public var isGamePaused(get, never):Bool;
	public var isGameOverState(get, never):Bool;
	function get_cameraFollowPoint():Dynamic return play.camFollow;
	function get_isGamePaused() return play.paused;
	function get_isGameOverState() return play.isDead;

	public function new(play:PlayState, song:String)
	{
		this.play = play;
		currentSong = {id: song, songName: song, difficulty: PlayState.storyDifficulty};
		currentStage = new VStage(this, play);
		healthBar = new VHealthBar(play);
		healthBarBG = {zIndex: 0, visible: true, alpha: 1.0, x: play.healthBar.x, y: play.healthBar.y,
			width: play.healthBar.width, height: play.healthBar.height};
		opponentStrumline = new VStrumline(play.opponentStrums);
		playerStrumline = new VStrumline(play.playerStrums);
	}

	function get_songScore() return play.songScore;
	function set_songScore(v:Int) return play.songScore = v;
	function get_songMisses() return play.songMisses;
	function set_songMisses(v:Int) return play.songMisses = v;
	function get_combo() return play.combo;
	function get_defaultCamZoom() return play.defaultCamZoom;
	function set_defaultCamZoom(v:Float) return play.defaultCamZoom = v;
	function get_paused() return play.paused;
	function get_boyfriend() return new VCharacter(this, null, null, 'bf');
	function get_dad() return new VCharacter(this, null, null, 'dad');
	function get_gf() return play.gf == null ? null : new VCharacter(this, null, null, 'gf');

	public function cameraFollow(x:Float, y:Float)
	{
		if(play.camFollow != null) play.camFollow.setPosition(x, y);
	}

	public function triggerEvent(name:String, ?v1:String, ?v2:String)
		play.triggerEvent(name, v1 == null ? '' : v1, v2 == null ? '' : v2, backend.Conductor.songPosition);

	public function endSong() play.endSong();

	function get_camGame() return play.camGame;
	function get_camHUD() return play.camHUD;
	function get_camCutscene() return play.camOther;
	function get_iconP1():Dynamic return play.iconP1;
	function get_iconP2():Dynamic return play.iconP2;
	function get_scoreText():Dynamic return play.scoreTxt;
	function get_health() return play.health;
	function set_health(value:Float) return play.health = value;
	function get_cameraBopMultiplier() return 1.0;
	function set_cameraBopMultiplier(value:Float)
	{
		flixel.FlxG.camera.zoom += value - 1;
		return value;
	}

	static function depth(sprite:FlxSprite):Int
	{
		if(Std.isOfType(sprite, VSprite)) return (cast sprite : VSprite).zIndex;
		if(Std.isOfType(sprite, VText)) return (cast sprite : VText).zIndex;
		if(Std.isOfType(sprite, VBackdrop)) return (cast sprite : VBackdrop).zIndex;
		return 0;
	}

	public function add(sprite:FlxSprite):FlxSprite
	{
		added.push(sprite);
		place(sprite);
		return sprite;
	}

	public function remove(sprite:FlxSprite, ?splice:Bool)
	{
		added.remove(sprite);
		return play.remove(sprite, true);
	}

	// zIndex negativo fica atrás das notas e da barra de vida
	function place(sprite:FlxSprite)
	{
		var zIndex:Int = depth(sprite);
		var at:Int = play.members.length;
		if(sprite.cameras == null || sprite.cameras.indexOf(play.camGame) >= 0 && zIndex >= 0)
		{
			// zIndex padrão do V-Slice: gf 100, dad 200, bf 300
			for (layer in [{z: 100, group: play.gfGroup}, {z: 200, group: play.dadGroup}, {z: 300, group: play.boyfriendGroup}])
			{
				var index:Int = play.members.indexOf(layer.group);
				if(zIndex < layer.z && index >= 0)
				{
					at = index;
					break;
				}
			}
		}
		else if(zIndex < 0)
			for (group in ([play.uiGroup, play.noteGroup, play.comboGroup] : Array<FlxBasic>))
			{
				var index:Int = play.members.indexOf(group);
				if(index >= 0 && index < at) at = index;
			}
		play.insert(at, sprite);
	}

	public function refresh()
	{
		for (sprite in added) play.remove(sprite, true);
		added.sort(function(a, b) return depth(a) - depth(b));
		for (sprite in added) place(sprite);
	}

	public function covers():Array<FlxSprite>
	{
		var list:Array<FlxSprite> = [];
		var file = backend.StageData.getStageFile(PlayState.curStage);
		if(file == null || file.objects == null) return list;
		for (data in (file.objects : Array<Dynamic>))
			if(data.vsCover == true && play.variables.exists(data.name))
				list.push(cast play.variables.get(data.name));
		return list;
	}
}

@:keep
class VStage
{
	var game:VPlayState;
	var play:PlayState;

	public function new(game:VPlayState, play:PlayState)
	{
		this.game = game;
		this.play = play;
	}

	// o conversor salva os objetos como nome_numero
	public function getNamedProp(name:String):Dynamic
	{
		if(play.variables.exists(name)) return play.variables.get(name);
		var pattern:EReg = new EReg('^' + EReg.escape(name) + '_[0-9]+$', '');
		for (key => value in play.variables)
			if(pattern.match(key)) return value;
		return null;
	}

	public function add(sprite:FlxSprite) return game.add(sprite);
	public function getDad() return new VCharacter(game, null, null, 'dad');
	public function getBoyfriend() return new VCharacter(game, null, null, 'bf');
	public function getGirlfriend() return play.gf == null ? null : new VCharacter(game, null, null, 'gf');

	public function addCharacter(character:VCharacter, type:String)
	{
		if(character == null || (type == 'gf' && play.gf == null)) return;
		play.triggerEvent('Change Character', type == 'bf' ? 'bf' : type, character.psychName, backend.Conductor.songPosition);
		character.role = type;
		var real:Character = character.sprite;
		if(real != null) real.visible = true;
	}

	// a troca é feita pelo addCharacter; não há o que remover antes
	public function remove(object:Dynamic, ?splice:Bool)
	{
		if(Std.isOfType(object, FlxSprite)) game.remove(object);
	}

	public function refresh() {}
}

// personagem do palco (role) ou um que ainda vai entrar (psychName)
@:keep
class VCharacter
{
	var game:VPlayState;
	public var role:String;
	public var psychName:String;
	var id:String;

	public var characterId(get, never):String;
	public var visible(get, set):Bool;
	public var color(get, set):Int;
	public var alpha(get, set):Float;
	public var x(get, set):Float;
	public var y(get, set):Float;
	public var sprite(get, never):Character;
	public var zIndex:Int = 200;
	public var idleSuffix(get, set):String;
	public var holdTimer(get, set):Float;
	public var animation(get, never):Dynamic;
	public var frame(get, never):Dynamic;

	function get_idleSuffix():String return sprite == null ? '' : sprite.idleSuffix;
	function set_idleSuffix(value:String):String
	{
		if(sprite != null)
		{
			sprite.idleSuffix = value;
			sprite.recalculateDanceIdle();
		}
		return value;
	}
	function get_holdTimer():Float return sprite == null ? 0 : sprite.holdTimer;
	function set_holdTimer(value:Float):Float
	{
		if(sprite != null) sprite.holdTimer = value;
		return value;
	}
	function get_animation():Dynamic return sprite == null ? null : sprite.animation;
	function get_frame():Dynamic return sprite == null ? null : sprite.frame;

	public function setColorTransform(rm:Float = 1, gm:Float = 1, bm:Float = 1, am:Float = 1, ro:Float = 0, go:Float = 0, bo:Float = 0, ao:Float = 0)
	{
		if(sprite != null) sprite.setColorTransform(rm, gm, bm, am, ro, go, bo, ao);
	}

	public function new(game:VPlayState, id:String, psychName:String, ?role:String)
	{
		this.game = game;
		this.id = id;
		this.psychName = psychName;
		this.role = role;
	}

	function get_sprite():Character
	{
		var play:PlayState = PlayState.instance;
		return switch(role)
		{
			case 'bf': play.boyfriend;
			case 'dad': play.dad;
			case 'gf': play.gf;
			default: null;
		}
	}

	function get_characterId() return sprite == null ? id : VSliceScripts.characterId(sprite.curCharacter);
	function get_visible() return sprite != null && sprite.visible;
	function set_visible(value:Bool)
	{
		if(sprite != null) sprite.visible = value;
		return value;
	}
	function get_color():Int return sprite == null ? 0xFFFFFFFF : sprite.color;
	function set_color(value:Int)
	{
		if(sprite != null) sprite.color = value;
		return value;
	}
	function get_alpha() return sprite == null ? 1 : sprite.alpha;
	function set_alpha(value:Float)
	{
		if(sprite != null) sprite.alpha = value;
		return value;
	}
	function get_x() return sprite == null ? 0 : sprite.x;
	function set_x(value:Float)
	{
		if(sprite != null) sprite.x = value;
		return value;
	}
	function get_y() return sprite == null ? 0 : sprite.y;
	function set_y(value:Float)
	{
		if(sprite != null) sprite.y = value;
		return value;
	}

	public function playAnimation(name:String, ?restart:Bool, ?ignoreOther:Bool)
	{
		if(sprite == null || !sprite.hasAnimation(name)) return;
		sprite.playAnim(name, restart == true);
		sprite.specialAnim = ignoreOther == true;
	}

	public var shader(get, set):Dynamic;
	function get_shader():Dynamic return sprite == null ? null : sprite.shader;
	function set_shader(value:Dynamic):Dynamic
	{
		if(sprite != null) sprite.shader = value;
		return value;
	}

	public function hasAnimation(name:String) return sprite != null && sprite.hasAnimation(name);
	public function getCurrentAnimation() return sprite == null ? '' : sprite.getAnimationName();

	public function set_characterType(type:String) {}
	public function initHealthIcon(isOpponent:Bool) {}
	public function destroy() {}
}

@:keep
class VHealthBar
{
	var play:PlayState;
	public function new(play:PlayState) this.play = play;

	public var visible(get, set):Bool;
	public var alpha(get, set):Float;
	function get_visible() return play.healthBar.visible;
	function set_visible(value:Bool) return play.healthBar.visible = value;
	function get_alpha() return play.healthBar.alpha;
	function set_alpha(value:Float) return play.healthBar.alpha = value;

	public var x(get, set):Float;
	public var y(get, set):Float;
	public var width(get, never):Float;
	public var height(get, never):Float;
	public var scale(get, never):flixel.math.FlxPoint;
	function get_x() return play.healthBar.x;
	function set_x(value:Float) return play.healthBar.x = value;
	function get_y() return play.healthBar.y;
	function set_y(value:Float) return play.healthBar.y = value;
	function get_width() return play.healthBar.width;
	function get_height() return play.healthBar.height;
	function get_scale():flixel.math.FlxPoint return play.healthBar.scale;

	public function createFilledBar(left:Int, right:Int) play.healthBar.setColors(left, right);
	public function updateBar() {}
}

@:keep
class VStrumline
{
	var strums:FlxTypedGroup<objects.StrumNote>;
	public function new(strums:FlxTypedGroup<objects.StrumNote>) this.strums = strums;

	public var alpha(get, set):Float;
	public var visible(get, set):Bool;
	function get_alpha() return strums.length > 0 ? strums.members[0].alpha : 1;
	function set_alpha(value:Float)
	{
		for (strum in strums.members) strum.alpha = value;
		return value;
	}
	public var x(get, set):Float;
	public var width(get, never):Float;
	function get_x() return strums.length > 0 ? strums.members[0].x : 0;
	function set_x(value:Float)
	{
		var move:Float = value - x;
		for (strum in strums.members) strum.x += move;
		return value;
	}
	function get_width()
	{
		if(strums.length < 1) return 0.0;
		var last = strums.members[strums.length - 1];
		return last.x + last.width - x;
	}
	function get_visible() return strums.visible;
	function set_visible(value:Bool) return strums.visible = value;
}
#end
