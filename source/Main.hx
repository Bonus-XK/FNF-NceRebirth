package;

import flixel.FlxGame;
import openfl.display.FPS;
import openfl.display.Sprite;
import states.TitleState;

class Main extends Sprite
{
	public function new()
	{
		super();
		// Parse debug launch shortcuts (--song / --state / --diff, or NC_* env vars)
		// before any game state is created. No effect on normal launches.
		AutoJump.init();
		addChild(new FlxGame(0, 0, TitleState));

		#if !mobile
		addChild(new FPS(10, 3, 0xFFFFFF));
		#end
	}
}
