package objects;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.util.FlxTimer;

using StringTools;

class Boyfriend extends Character
{
	public var stunned:Bool = false;

	public function new(x:Float, y:Float, ?char:String = 'bf')
	{
		super(x, y, char, true);
	}

	override function update(elapsed:Float)
	{
		if (!debugMode)
		{
			syncAnimFlags();

			if (singAnim)
			{
				holdTimer += elapsed;
			}
			else
				holdTimer = 0;

			var cur = animation.curAnim;
			if (cur != null)
			{
				if (missAnim && cur.finished)
				{
					playAnim('idle', true, false, 10);
				}

				if (cur.name == 'firstDeath' && cur.finished)
				{
					playAnim('deathLoop');
				}
			}
		}

		super.update(elapsed);
	}
}
