//
//  ofxScreenSaverApp.h
//  ScreenSaverOF
//
//  Created by Oriol Ferrer Mesià on 26/01/2021.
//Copyright © 2021 Oriol Ferrer Mesià. All rights reserved.
//

#pragma once

#include "ofBaseApp.h"
#include "ofRectangle.h"
#include "ofxScreenSaverWindow.h"

class ofxScreenSaverApp : public ofBaseApp {
public:
	// Called before rendering, including when Options opens first. Register values only.
	virtual void setupParameters() {}
	virtual void supplyWindowSettings(ofxScreenSaverWindowSettings &, bool) {}
	virtual void viewCreated(bool, const ofRectangle &, float) {}
	virtual bool hasConfigureSheet() { return true; }

	// Called after setup and after saving Options, with this sketch's OpenGL context current.
	virtual void reloadSSaverSettings() {}
};
