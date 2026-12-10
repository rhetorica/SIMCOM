
#ifndef _OBJECTS_LSL_
#define _OBJECTS_LSL_

/*

   ***********************************************************
   *                                                         *
   *    NANITE SYSTEMS ADVANCED TACTICAL OPERATING SYSTEM    *
   *                                                         *
   *                    OBJECTS COMPONENT                    *
   *                                                         *
   *       Copyright, (C) Nanite Systems Corp., 2021-26      *
   *                                                         *
   ***********************************************************
   
   THE SOURCE CODE FOR THIS LIBRARY COMPONENT IS PROVIDED TO
   NANITE SYSTEMS CUSTOMERS FOR DEVELOPMENT OF COMPATIBLE
   SOFTWARE.
   
   BY USING THIS CODE, YOU AGREE NOT TO MODIFY OR DISTRIBUTE
   IT FOR COMMERCIAL GAIN, EXCEPT IN A COMPILED PRODUCT. YOU
   MAY PROVIDE THE SOURCE CODE OF THIS FILE FOR FREE OR
   INCLUDED WITH YOUR OWN DEVELOPMENT PACKAGE AS LONG AS THIS
   NOTICE IS INCLUDED AND THE REST OF THE FILE IS UNMODIFIED.
   
   INTERACTIONS WITH OTHER COMPONENTS OF THE OPERATING SYSTEM
   ARE SUBJECT TO THE APPROPRIATE END-USER LICENSE AGREEMENT
   (EULA).
   
   IDV:				F0960303D0002
   VENDOR DUNS:     005128988
   
*/

#ifndef ZR
	#define ZR ZERO_ROTATION
#endif

#ifndef ZV
	#define ZV ZERO_VECTOR
#endif

#ifndef ONES
	#define ONES <1, 1, 1>
#endif

#ifndef setp
	#define setp(__link, ...) llSetLinkPrimitiveParamsFast(__link, __VA_ARGS__)
#endif

#ifndef getp
	#define getp(__link, ...) llGetLinkPrimitiveParams(__link, __VA_ARGS__)
#endif

#ifndef geto
	#define geto(__uuid, ...) llGetObjectDetails(__uuid, __VA_ARGS__)
#endif

#ifndef object_pos
	#define object_pos(__object) llList2Vector(llGetObjectDetails(__object, [OBJECT_POS]), 0)
#endif

#ifndef link_desc
	#define link_desc(__link) llList2String(llGetLinkPrimitiveParams(__link, [PRIM_DESC]), 0)
#endif

#ifndef object_exists
	#define object_exists(__object) llGetListLength(llGetObjectDetails(__object, [OBJECT_POS]))
#endif

#ifndef is_avatar
	#define is_avatar(__object) (llGetAgentSize(__object) != ZERO_VECTOR)
#endif

#ifndef avatar_exists
	#define avatar_exists(__object) (llGetAgentSize(__object) != ZERO_VECTOR)
#endif

#define OVER_1024 0.0009765625
#define OVER_512 0.001953125
#define OVER_256 0.00390625


#ifndef TEXTURE_SPROINK
	// test asset:
	#define TEXTURE_SPROINK "292fade1-c603-405f-a70b-5f17836f8d8e"
#endif

// list_prims(): quickly list prims in local, useful as a debugging tool since firestorm can't reliably keep prims in order

list_prims() {
	integer pi = llGetNumberOfPrims();
	while(pi--)
		llOwnerSay("Link " + (string)(pi+1) + ": " + llGetLinkName(pi+1) + "\n" + llList2String(llGetLinkPrimitiveParams(pi+1, [PRIM_DESC]), 0));
}

#define bounds(_low,     _val, _high) ((_low <= _val) && (_high >  _val))
#define bounds_in(_low,  _val, _high) ((_low <= _val) && (_high >= _val))
#define bounds_ex(_low,  _val, _high) ((_low <  _val) && (_high >  _val))
#define bounds_odd(_low, _val, _high) ((_low <  _val) && (_high >= _val))

#define between(_low,    _val, _high) bounds_ex(_low, _val, _high)

#define within(_low,     _val, _range) bounds(    _low, _val, (_low + _range))
#define within_in(_low,  _val, _range) bounds_in( _low, _val, (_low + _range))
#define within_ex(_low,  _val, _range) bounds_ex( _low, _val, (_low + _range))
#define within_odd(_low, _val, _range) bounds_odd(_low, _val, (_low + _range))

// do two spans overlap?
#define overlaps(_low1, _high1, _low2, _high2) (bounds_in(_low1, _low2, _high1) || bounds_in(_low1, _high2, _high1) || bounds_in(_low2, _low1, _high2))

#endif // _OBJECTS_LSL_
