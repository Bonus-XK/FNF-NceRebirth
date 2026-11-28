package stage;

/**
 * Data-only definition, mirroring FunkinCrew v0.8.x stage JSON structure.
 * Stages live in assets/stages/<id>.json and are loaded by StageLoader.
 */
typedef StagePropData =
{
	var name:String;
	var assetPath:String;
	/** offset from screen centre, e.g. [-600,-200] */
	var position:Array<Float>;
	var scale:Array<Float>;
	var scroll:Array<Float>;
	var zIndex:Int;
	/** 0 = static; >0 = dance every N beats */
	var danceEvery:Int;
	var animType:String;
	var isPixel:Bool;
	var animations:Array<Dynamic>;
	var startingAnimation:String;
}

typedef StageCharData =
{
	var position:Array<Float>;
	var cameraOffsets:Array<Float>;
	var zIndex:Int;
}

typedef StageData =
{
	var name:String;
	var directory:String;
	var cameraZoom:Float;
	var props:Array<StagePropData>;
	var characters:Dynamic; // { bf:StageCharData, dad:..., gf:... }
}
