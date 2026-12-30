package states.editors.content;

typedef StageAsset = {key:String, kind:String, folder:String};

// lista as imagens do mod/jogo separadas por pasta (PNG, XML animado ou ATLAS)
class StageAssetBrowser extends MusicBeatSubstate
{
	static inline var ROWS = 19;
	var items:Array<{label:String, asset:StageAsset}> = [];
	var rows:Array<FlxText> = [];
	var preview:FlxSprite;
	var info:FlxText;
	var scroll:Int = 0;
	var hovered:Int = -1;
	var lastShown:String = '';
	var onPick:StageAsset->Void;
	var wait:Float = 0.15;

	public function new(camera:FlxCamera, level:String, onPick:StageAsset->Void)
	{
		super();
		this.onPick = onPick;
		cameras = [camera];

		var roots:Array<{path:String, name:String}> = [];
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
			roots.push({path: Paths.mods('${Mods.currentModDirectory}/images'), name: 'MOD ${Mods.currentModDirectory}'});
		roots.push({path: Paths.mods('images'), name: 'mods/images'});
		if(level != null && level.length > 0) roots.push({path: 'assets/$level/images', name: 'assets/$level'});
		roots.push({path: Paths.getSharedPath('images'), name: 'assets/shared'});

		for (root in roots) scan(root.path, '', root.name, 0);

		var bg:FlxSprite = new FlxSprite().makeGraphic(1, 1, 0xF0120F22);
		bg.scale.set(FlxG.width, FlxG.height);
		bg.updateHitbox();
		bg.scrollFactor.set();
		add(bg);

		var title:FlxText = new FlxText(30, 14, FlxG.width - 60, 'IMAGENS  -  clique para escolher | roda do mouse rola | ESC fecha', 20);
		title.scrollFactor.set();
		title.color = 0xFFB9A8FF;
		add(title);

		for (i in 0...ROWS)
		{
			var text:FlxText = new FlxText(30, 55 + i * 34, 760, '', 16);
			text.scrollFactor.set();
			rows.push(text);
			add(text);
		}

		preview = new FlxSprite();
		preview.scrollFactor.set();
		preview.visible = false;
		add(preview);

		info = new FlxText(820, 500, 430, '', 16);
		info.scrollFactor.set();
		add(info);
		refresh();
	}

	function scan(base:String, sub:String, rootName:String, depth:Int)
	{
		var dir:String = sub.length > 0 ? '$base/$sub' : base;
		if(depth > 4 || !FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return;

		var files:Array<String> = FileSystem.readDirectory(dir);
		files.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
		var folder:String = '$rootName/$sub';

		if(sub.length > 0 && files.contains('Animation.json')) // atlas = a pasta inteira
		{
			items.push({label: '$folder   [ATLAS]', asset: {key: sub, kind: 'ATLAS', folder: folder}});
			return;
		}

		var header:Bool = false;
		for (file in files)
		{
			if(!file.toLowerCase().endsWith('.png')) continue;
			var name:String = file.substr(0, file.length - 4);
			var key:String = sub.length > 0 ? '$sub/$name' : name;
			var kind:String = FileSystem.exists('$dir/$name.xml') ? 'XML' : 'PNG';
			if(!header) items.push({label: '== $folder ==', asset: null});
			header = true;
			items.push({label: '      $name   [$kind]', asset: {key: key, kind: kind, folder: folder}});
		}
		for (file in files)
			if(FileSystem.isDirectory('$dir/$file'))
				scan(base, sub.length > 0 ? '$sub/$file' : file, rootName, depth + 1);
	}

	function refresh()
	{
		for (i => row in rows)
		{
			var item = items[scroll + i];
			row.text = item != null ? item.label : '';
		}
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		wait -= elapsed;
		if(FlxG.keys.justPressed.ESCAPE)
		{
			close();
			return;
		}

		if(FlxG.mouse.wheel != 0)
		{
			scroll = Std.int(Math.max(0, Math.min(items.length - ROWS, scroll - FlxG.mouse.wheel * 3)));
			refresh();
		}

		hovered = -1;
		var mouseY:Float = FlxG.mouse.screenY;
		if(FlxG.mouse.screenX < 800 && mouseY >= 55 && mouseY < 55 + ROWS * 34)
			hovered = scroll + Std.int((mouseY - 55) / 34);

		var item = items[hovered];
		for (i => row in rows)
		{
			var it = items[scroll + i];
			row.color = (it != null && it.asset == null) ? 0xFF7FE8FF : (scroll + i == hovered ? FlxColor.YELLOW : FlxColor.WHITE);
		}

		if(item == null || item.asset == null) return;
		showPreview(item.asset);
		if(wait <= 0 && FlxG.mouse.justPressed)
		{
			close();
			onPick(item.asset);
		}
	}

	function showPreview(asset:StageAsset)
	{
		var id:String = asset.folder + asset.key;
		if(id == lastShown) return;
		lastShown = id;
		info.text = 'Pasta: ${asset.folder}\nNome: ${asset.key}\nTipo: ${asset.kind}';

		var graphic = Paths.image(asset.kind == 'ATLAS' ? '${asset.key}/spritemap1' : asset.key);
		preview.visible = graphic != null;
		if(graphic == null) return;
		preview.loadGraphic(graphic);
		var size:Float = Math.min(1, Math.min(400 / preview.frameWidth, 400 / preview.frameHeight));
		preview.scale.set(size, size);
		preview.updateHitbox();
		preview.setPosition(1040 - preview.width / 2, 270 - preview.height / 2);
	}
}
