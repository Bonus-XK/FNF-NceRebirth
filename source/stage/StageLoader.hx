package stage;

import haxe.Json;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import lime.utils.Assets;

using StringTools;

/**
 * Minimal data-driven stage loader. Reads a FunkinCrew-style stage JSON and
 * builds the background props. Character positioning / camera offsets stay in
 * PlayState for now (they are already correct for this engine).
 */
class StageLoader
{
	public static function load(id:String, group:FlxGroup):StageData
	{
		var path:String = 'assets/stages/' + id + '.json';
		if (!Assets.exists(path))
			return null;

		var raw:String = Assets.getText(path).trim();
		var data:StageData = cast Json.parse(raw);
		if (data == null || data.props == null)
			return null;

		for (p in data.props)
		{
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
				var img:String = 'assets/images/stages/' + p.assetPath + '.png';
				if (!Assets.exists(img))
					img = 'assets/images/' + p.assetPath + '.png';
				if (!Assets.exists(img))
					continue;
				spr.loadGraphic(img);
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

		return data;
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

	/** Character position from stage JSON, e.g. StageLoader.charPos(data,'bf'). */
	public static function charPos(data:StageData, id:String):Array<Float>
	{
		if (data == null || data.characters == null)
			return [];
		var c:Dynamic = Reflect.field(data.characters, id);
		return c != null && c.position != null ? c.position : [];
	}
}
