package;

import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFormat;

/**
 * FPS readout that doesn't fight the framerate it is displaying.
 *
 * openfl's built-in FPS class pushes/shifts a time array every frame (O(n) with
 * n = frames per second) and rewrites its TextField almost every frame, which
 * costs real milliseconds once the framerate is unlocked. This one only touches
 * the text a few times per second.
 */
class FpsCounter extends TextField
{
	static inline var REFRESH:Float = 0.25;

	var frames:Int = 0;
	var elapsed:Float = 0;
	var last:Float = 0;

	public function new(x:Float, y:Float, color:Int)
	{
		super();

		this.x = x;
		this.y = y;
		selectable = false;
		mouseEnabled = false;
		defaultTextFormat = new TextFormat("_sans", 12, color);
		text = "FPS: ";

		last = openfl.Lib.getTimer() / 1000;
		addEventListener(Event.ENTER_FRAME, onEnterFrame);
	}

	function onEnterFrame(_:Event):Void
	{
		var now:Float = openfl.Lib.getTimer() / 1000;
		elapsed += now - last;
		last = now;
		frames++;

		if (elapsed >= REFRESH)
		{
			text = "FPS: " + Math.round(frames / elapsed);
			frames = 0;
			elapsed = 0;
		}
	}
}
