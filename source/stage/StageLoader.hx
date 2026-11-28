package stage;

import haxe.Json;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import lime.utils.Assets;

// StagePropData / StageCharData live inside the StageData module, so they
// must be imported by full path even though we share the package.
import stage.StageData;
import stage.StageData.StagePropData;
import stage.StageData.StageCharData;

using StringTools;

/**
 * Minimal data-driven stage loader. Reads a FunkinCrew-style stage JSON and
 * builds the background props. Character positioning / camera offsets stay in
 * PlayState for now (they are already correct for this engine).
 */
class StageLoader
{
	/**
	 * Asset aliases: official stages that ship Adobe-Animate atlases (which need
	 * the flxanimate library) fall back to the equivalent sparrow export this
	 * engine already ships.
	 *   official assetPath -> {png, xml} paths
	 */
	static var ALIASES:Map<String, {png:String, xml:String}> = [
		'halloween_bg' => {png: 'assets/images/halloween_bg.png', xml: 'assets/images/halloween_bg.xml'}
	];

	/**
	 * Official animation name -> frame prefix in this engine's sparrow export.
	 * Only needed where the two exports name their frames differently.
	 */
	static var ANIM_PREFIX:Map<String, String> = [
		'static' => 'halloweem bg0',
		'thunder' => 'halloweem bg lightning strike'
	];

	/** Sprite animations from the alias atlas, keyed by prop name. */
	public static var animatedProps:Array<FlxSprite> = [];

	/** Data of the stage loaded most recently (used by PlayState for
	 *  character positions and camera offsets). */
	public static var lastLoaded:StageData = null;

	public static function load(id:String, group:FlxGroup, ?skip:Array<String>):StageData
	{
		animatedProps = [];
		var skipList:Array<String> = skip == null ? [] : skip;
		var path:String = 'assets/stages/' + id + '.json';
		if (!Assets.exists(path))
		{
			trace('[Stage] WARNING: ' + path + ' not found - stage will render no props. '
				+ 'Check that Project.xml declares <assets path="assets/stages" />.');
			return null;
		}

		var raw:String = Assets.getText(path).trim();
		var data:StageData = cast Json.parse(raw);
		if (data == null || data.props == null)
		{
			trace('[Stage] WARNING: ' + path + ' parsed but has no props.');
			return null;
		}

		for (p in data.props)
		{
			if (skipList.indexOf(p.assetPath) != -1)
				continue;

			var spr:FlxSprite = new FlxSprite();
			var isColor:Bool = false;

			if (p.assetPath != null && p.assetPath.startsWith('#'))
			{
				// solid colour prop: scale encodes pixel width/height, not a multiplier
				isColor = true;
				var w:Int = p.scale != null && p.scale.length > 0 ? Std.int(p.scale[0]) : 100;
				var h:Int = p.scale != null && p.scale.length > 1 ? Std.int(p.scale[1]) : 100;
				spr.makeGraphic(w, h, flixel.util.FlxColor.fromString(p.assetPath));
			}
			else
			{
				var alias = ALIASES.get(p.assetPath);
				if (alias != null && Assets.exists(alias.png) && Assets.exists(alias.xml))
				{
					// animateatlas prop rendered from the sparrow export this engine ships
					spr.frames = flixel.graphics.frames.FlxAtlasFrames.fromSparrow(alias.png, alias.xml);
					applyAnimations(spr, p);
				}
				else
				{
					var base:String = 'assets/images/stages/' + p.assetPath;
					var png:String = base + '.png';
					if (!Assets.exists(png))
					{
						base = 'assets/images/' + p.assetPath;
						png = base + '.png';
					}
					if (!Assets.exists(png))
						continue;

					if (p.animType == 'packer' && Assets.exists(base + '.txt'))
					{
						// sprite-sheet packer atlas (e.g. weeb/weebTrees)
						var frames = flixel.graphics.frames.FlxAtlasFrames.fromSpriteSheetPacker(png, base + '.txt');
						if (frames != null && p.animations != null && p.animations.length > 0)
						{
							spr.frames = frames;
							applyAnimations(spr, p);
						}
						else
							spr.loadGraphic(png);
					}
					else if (p.animType == 'sparrow' && Assets.exists(base + '.xml'))
					{
						if (p.animations != null && p.animations.length > 0)
						{
							spr.frames = flixel.graphics.frames.FlxAtlasFrames.fromSparrow(png, base + '.xml');
							applyAnimations(spr, p);
						}
						else
							spr.loadGraphic(png);
					}
					else
						spr.loadGraphic(png);
				}
			}

			if (p.position != null && p.position.length >= 2)
			{
				spr.x = p.position[0];
				spr.y = p.position[1];
			}
			if (!isColor && p.scale != null && p.scale.length >= 2)
			{
				// official JSON's scale is already the final multiplier
				// (pixel props are authored with scale 6 directly).
				spr.scale.set(p.scale[0], p.scale[1]);
				spr.updateHitbox();
			}
			if (p.scroll != null && p.scroll.length >= 2)
				spr.scrollFactor.set(p.scroll[0], p.scroll[1]);

			spr.antialiasing = !(p.isPixel == true);
			spr.active = false;
			group.add(spr);
		}

		lastLoaded = data;
		return data;
	}

	/**
	 * Register the animations declared in the stage JSON and play the first one
	 * (or `startingAnimation` when given). Animation data is either a sparrow
	 * `prefix` or explicit `frameIndices`.
	 */
	static function applyAnimations(spr:FlxSprite, p:StagePropData):Void
	{
		var anims:Array<Dynamic> = p.animations;
		if (anims == null || anims.length == 0)
			return;

		for (a in anims)
		{
			var name:String = a.name;
			var rate:Int = (a.frameRate != null && a.frameRate > 0) ? Std.int(a.frameRate) : 24;
			var looped:Bool = a.looped == null ? true : (a.looped == true);
			try
			{
				if (a.frameIndices != null && a.frameIndices.length > 0)
				{
					var ids:Array<Int> = [];
					var rawIndices:Array<Dynamic> = cast a.frameIndices;
					for (i in rawIndices) ids.push(Std.int(i));
					spr.animation.add(name, ids, rate, looped);
				}
				else if (a.prefix != null)
				{
					// official prefix -> this engine's sparrow frame prefix
					var mapped:String = ANIM_PREFIX.exists(a.prefix) ? ANIM_PREFIX.get(a.prefix) : a.prefix;
					if (name == 'lightning' || name == 'thunder')
					{
						rate = 24;
						looped = false;
					}
					spr.animation.addByPrefix(name, mapped, rate, looped);
				}
			}
			catch (err:Dynamic) {}
		}

		var start:String = p.startingAnimation;
		if (start == null && anims.length > 0) start = anims[0].name;
		if (start != null)
		{
			try
			{
				spr.animation.play(start);
			}
			catch (err:Dynamic) {}
		}

		// An atlas keeps the whole spritesheet as its graphic, so width/height
		// would be the size of the SHEET (e.g. 3591x1538) instead of one frame.
		// Reset to the first frame before any scale is applied.
		if (spr.frames != null)
		{
			var first = spr.frames.frames != null && spr.frames.frames.length > 0 ? spr.frames.frames[0] : null;
			if (first != null)
			{
				var fw:Int = Std.int(first.sourceSize.x);
				var fh:Int = Std.int(first.sourceSize.y);
				if (fw > 0 && fh > 0)
				{
					spr.width = fw;
					spr.height = fh;
				}
			}
		}

		if (spr.animation.getByName(start) != null)
			animatedProps.push(spr);
	}

	/** Stage JSON cameraZoom, or a fallback if the stage has no data. */
	public static function cameraZoom(id:String, fallback:Float):Float
	{
		var path:String = 'assets/stages/' + id + '.json';
		if (!Assets.exists(path))
			return fallback;
		try
		{
			var d:StageData = cast Json.parse(Assets.getText(path));
			var z:Float = d.cameraZoom;
			return (z > 0 && Math.isFinite(z)) ? z : fallback;
		}
		catch (e:Dynamic)
		{
			return fallback;
		}
	}

	/** Camera offset for a character from the stage JSON, e.g. ('bf') -> [-100,-100]. */
	public static function cameraOffsets(data:StageData, id:String):Array<Float>
	{
		if (data == null || data.characters == null)
			return [];
		var c:Dynamic = Reflect.field(data.characters, id);
		if (c == null)
			return [];
		var o:Dynamic = Reflect.field(c, 'cameraOffsets');
		return o != null ? cast o : [];
	}

	/** Character position from stage JSON, e.g. StageLoader.charPos(data,'bf'). */
	public static function charPos(data:StageData, id:String):Array<Float>
	{
		if (data == null || data.characters == null)
			return [];
		var c:Dynamic = Reflect.field(data.characters, id);
		return c != null && c.position != null ? c.position : [];
	}
}
