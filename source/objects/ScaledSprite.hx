package objects;

import flixel.graphics.frames.FlxFramesCollection;

// Sprite de stage que guarda a imagem reduzida na memória, mas se comporta
// (tamanho, escala, posição) como se ela tivesse o tamanho original.
class ScaledSprite extends FlxSprite
{
	public var lowFactor(default, null):Float = 1;

	public function loadImage(image:String)
	{
		if(Std.isOfType(FlxG.state, states.PlayState) && backend.LowSprites.canUseStatic(image))
		{
			var small = backend.LowSprites.loadStatic(image);
			if(small != null)
			{
				loadGraphic(small);
				lowFactor = backend.LowSprites.factor();
				updateHitbox();
				return;
			}
		}
		loadGraphic(Paths.image(image));
	}

	// spritesheet animado com XML (Sparrow)
	public function loadAtlas(image:String)
	{
		if(Std.isOfType(FlxG.state, states.PlayState) && backend.LowSprites.canUse(image))
		{
			var small = backend.LowSprites.load(image);
			if(small != null)
			{
				frames = small;
				lowFactor = backend.LowSprites.factor();
				updateHitbox();
				return;
			}
		}
		frames = Paths.getAtlas(image);
	}

	// qualquer imagem nova (loadGraphic, makeGraphic...) volta ao normal
	override function set_frames(value:FlxFramesCollection):FlxFramesCollection
	{
		lowFactor = 1;
		return super.set_frames(value);
	}

	override public function updateHitbox():Void
	{
		if(lowFactor == 1)
		{
			super.updateHitbox();
			return;
		}
		var fullWidth:Float = frameWidth / lowFactor;
		var fullHeight:Float = frameHeight / lowFactor;
		width = Math.abs(scale.x) * fullWidth;
		height = Math.abs(scale.y) * fullHeight;
		offset.set(-0.5 * (width - fullWidth), -0.5 * (height - fullHeight));
		origin.set(fullWidth * 0.5, fullHeight * 0.5);
	}

	override public function setGraphicSize(newWidth = 0.0, newHeight = 0.0):Void
	{
		super.setGraphicSize(newWidth, newHeight);
		if(lowFactor != 1 && (newWidth > 0 || newHeight > 0))
			scale.set(scale.x * lowFactor, scale.y * lowFactor);
	}

	override public function draw():Void
	{
		if(lowFactor == 1)
		{
			super.draw();
			return;
		}
		var scaleX:Float = scale.x, scaleY:Float = scale.y;
		var originX:Float = origin.x, originY:Float = origin.y;
		var offsetX:Float = offset.x, offsetY:Float = offset.y;

		scale.set(scaleX / lowFactor, scaleY / lowFactor);
		origin.set(originX * lowFactor, originY * lowFactor);
		offset.set(offsetX + originX * (lowFactor - 1), offsetY + originY * (lowFactor - 1));
		super.draw();

		scale.set(scaleX, scaleY);
		origin.set(originX, originY);
		offset.set(offsetX, offsetY);
	}
}
