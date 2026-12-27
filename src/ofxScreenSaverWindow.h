//
//  ofxScreenSaverWindow.h
//  ofxScreenSaver
//
//  Created by Nick Hardeman on 1/24/14.
//
//

#pragma once

#include "ofConstants.h"
#include "ofAppBaseWindow.h"

#if defined(__OBJC__)
#import <Cocoa/Cocoa.h>
#else
typedef void* id;
#endif

class ofBaseApp;
class ofCoreEvents;
class ofPath;
class of3dGraphics;
class ofBaseRenderer;
class ofxScreenSaverGLView;

///////////////////////////////////////////////////////////////////////////////

class ofxScreenSaverWindowSettings: public ofGLWindowSettings{
friend class ofxScreenSaverWindow;
public:
	ofxScreenSaverWindowSettings(bool wantsRetina){ retina = wantsRetina;}

	ofxScreenSaverWindowSettings(const ofGLWindowSettings & settings)
	:ofGLWindowSettings(settings){}

	int numSamples = 4;
	int depthBits = 24;
	int stencilBits = 0;
	int alphaBits = 8;
private:
	bool retina = false;
};


/////////////////////////////////////////////////////////////////////////////////


class ofxScreenSaverWindow : public ofAppBaseGLWindow {

public:

	ofxScreenSaverWindow();
	~ofxScreenSaverWindow();

	static bool doesLoop(){ return false; }
	static bool allowsMultiWindow(){ return true; }
	static void loop(){};
	static bool needsPolling(){ return false; }
	static void pollEvents(){};

	static void exitApp();
	
	void setup(const ofGLWindowSettings & settings) override;
	void setup(const ofxScreenSaverWindowSettings & settings, id ssView);

	void update() override;
	void draw() override;

	void close() override;
	void makeCurrent() override;
	void setWindowShouldClose() override { closeRequested = true; }
	bool getWindowShouldClose() override { return closeRequested; }

	void enableSetupScreen() override;
	void disableSetupScreen() override;

	glm::vec2 getWindowPosition() override;
	glm::vec2 getWindowSize() override;
	glm::vec2 getScreenSize() override;

	int getWidth() override;
	int getHeight() override;

	float getUiScale(){return pixelScreenCoordScale;} //retina : 2;  !retina : 1

	void setVerticalSync(bool enabled) override;

	ofCoreEvents & events() override;
	std::shared_ptr<ofBaseRenderer> & renderer() override;

	id getGlView();

private:

	void updateDrawableSize();

	int width = 0;
	int height = 0;
	bool bEnableSetupScreen = true;

	float pixelScreenCoordScale = 1;
	id glView = nullptr;
	bool highResolution = false;
	bool closeRequested = false;

	std::unique_ptr<ofCoreEvents> coreEvents;
	std::shared_ptr<ofBaseRenderer> currentRenderer;
};
