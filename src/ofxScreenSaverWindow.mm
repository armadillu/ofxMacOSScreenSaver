//
//  ofxScreenSaverWindow.cpp
//  ofxScreenSaver
//
//  Created by Nick Hardeman on 1/24/14.
//
//

#include "ofxScreenSaverWindow.h"

#include "ofBaseApp.h"
#include "ofEvents.h"
#include "ofUtils.h"
#include "ofGraphics.h"
#include "ofAppRunner.h"
#include "ofGLProgrammableRenderer.h"
#include "ofGLRenderer.h"
#import "ofxScreenSaverGLView.h"
#include <AppKit/AppKit.h>
#import <ScreenSaver/ScreenSaver.h>


ofxScreenSaverWindow::ofxScreenSaverWindow()
: coreEvents(std::make_unique<ofCoreEvents>()) {}

ofxScreenSaverWindow::~ofxScreenSaverWindow() {
	close();
}

id ofxScreenSaverWindow::getGlView(){
	return glView;
}


void ofxScreenSaverWindow::setup(const ofGLWindowSettings & settings){
	ofLogError("ofxMacOSScreenSaver") << "Saver windows require a ScreenSaverView";
}

void ofxScreenSaverWindow::setup(const ofxScreenSaverWindowSettings & settings, id ssView){

	width = settings.getWidth();
	height = settings.getHeight();

	std::vector<NSOpenGLPixelFormatAttribute> attribs;

	if(settings.glVersionMajor >= 4){
		ofLogNotice("ofxScreenSaverWindow") << "requesting GL 4.1";
		attribs.push_back(NSOpenGLPFAOpenGLProfile);
		attribs.push_back(NSOpenGLProfileVersion4_1Core);
	}else{
		if(settings.glVersionMajor >= 3){
			ofLogNotice("ofxScreenSaverWindow") << "requesting GL 3.2";
			attribs.push_back(NSOpenGLPFAOpenGLProfile);
			attribs.push_back(NSOpenGLProfileVersion3_2Core);
		}else{
			ofLogNotice("ofxScreenSaverWindow") << "requesting GL 2.1";
		}
	}

	attribs.push_back(NSOpenGLPFAAccelerated);
	attribs.push_back(NSOpenGLPFAClosestPolicy);
	attribs.push_back(NSOpenGLPFADoubleBuffer);
	if (settings.numSamples > 0) {
		attribs.push_back(NSOpenGLPFASampleBuffers);
		attribs.push_back(1);
		attribs.push_back(NSOpenGLPFASamples);
		attribs.push_back(settings.numSamples);
		attribs.push_back(NSOpenGLPFAMultisample);
	}
	attribs.push_back(NSOpenGLPFANoRecovery);
	attribs.push_back(NSOpenGLPFADepthSize);
	attribs.push_back(settings.depthBits);
	attribs.push_back(NSOpenGLPFAStencilSize);
	attribs.push_back(settings.stencilBits);
	attribs.push_back(NSOpenGLPFAAlphaSize);
	attribs.push_back(settings.alphaBits);
	attribs.push_back(0);

	id pixelFormat = [[NSOpenGLPixelFormat alloc] initWithAttributes:attribs.data()];
	if (pixelFormat == nil){
		ofLogError("ofxScreenSaverWindow") << "can't create PixelFormat!";
		return;
	}

	ScreenSaverView * saver = (ScreenSaverView *)ssView;
	NSOpenGLView * drawable = [[SCREENSAVER_GLVIEW alloc] initWithFrame:saver.bounds pixelFormat:pixelFormat];
	if (!drawable.openGLContext) {
		ofLogError("ofxMacOSScreenSaver") << "Could not create the OpenGL context";
		return;
	}

	glView = drawable;
	highResolution = settings.retina;
	drawable.wantsBestResolutionOpenGLSurface = highResolution;
	drawable.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	[saver addSubview:drawable];
	// AppKit drives the saver timer, so NSOpenGLView's drawRect may never run.
	[drawable.openGLContext setView:drawable];
	[drawable.openGLContext update];
	makeCurrent();
	updateDrawableSize();

	glewExperimental = GL_TRUE;
	const GLenum result = glewInit();
	if (result != GLEW_OK) {
		ofLogError("ofxMacOSScreenSaver") << "glewInit: " << glewGetErrorString(result);
		close();
		return;
	}

	if (settings.glVersionMajor >= 3) {
		auto renderer = std::make_shared<ofGLProgrammableRenderer>(this);
		renderer->setup(settings.glVersionMajor, settings.glVersionMinor);
		currentRenderer = renderer;
	} else {
		auto renderer = std::make_shared<ofGLRenderer>(this);
		renderer->setup();
		currentRenderer = renderer;
	}

	ofLogNotice("ofxScreenSaverWindow") << "GL Version: " << glGetString(GL_VERSION);
}

void ofxScreenSaverWindow::setVerticalSync(bool enabled){

	if(glView){
		GLint i = enabled ? 1 : 0;
		[[glView openGLContext] setValues:&i forParameter:NSOpenGLCPSwapInterval];
	}
}


void ofxScreenSaverWindow::makeCurrent() {
	[[glView openGLContext] makeCurrentContext];
}

void ofxScreenSaverWindow::close() {
	NSOpenGLView * drawable = glView;
	if (!drawable) return;
	NSOpenGLContext * previous = [NSOpenGLContext currentContext];
	makeCurrent();
	currentRenderer.reset();
	[drawable.openGLContext clearDrawable];
	[drawable removeFromSuperview];
	glView = nil;
	if (previous && previous != drawable.openGLContext) [previous makeCurrentContext];
	else [NSOpenGLContext clearCurrentContext];
}

void ofxScreenSaverWindow::updateDrawableSize() {
	NSOpenGLView * drawable = glView;
	const NSSize points = drawable.bounds.size;
	const NSSize pixels = highResolution ? [drawable convertRectToBacking:drawable.bounds].size : points;
	pixelScreenCoordScale = highResolution ? drawable.window.backingScaleFactor : 1;
	const int nextWidth = pixels.width;
	const int nextHeight = pixels.height;
	if (nextWidth == width && nextHeight == height) return;
	width = nextWidth;
	height = nextHeight;
	[drawable.openGLContext update];
	if (currentRenderer) coreEvents->notifyWindowResized(width, height);
}

void ofxScreenSaverWindow::update() {
	updateDrawableSize();
	events().notifyUpdate();
}

void ofxScreenSaverWindow::draw() {
	currentRenderer->startRender();
	if (bEnableSetupScreen) currentRenderer->setupScreen();
	events().notifyDraw();
	currentRenderer->finishRender();
	[[glView openGLContext] flushBuffer];
}

void ofxScreenSaverWindow::exitApp(){
	ofExit();
}


glm::vec2 ofxScreenSaverWindow::getWindowPosition(){
	return {0.f, 0.f};
}


glm::vec2 ofxScreenSaverWindow::getWindowSize(){
	return {width, height};
}


glm::vec2 ofxScreenSaverWindow::getScreenSize(){
	return {width, height};
}



int	ofxScreenSaverWindow::getWidth(){
	return width;
}


int	ofxScreenSaverWindow::getHeight(){
	return height;
}



ofCoreEvents & ofxScreenSaverWindow::events(){
	return *coreEvents;
}

std::shared_ptr<ofBaseRenderer> & ofxScreenSaverWindow::renderer(){
	return currentRenderer;
}

void ofxScreenSaverWindow::enableSetupScreen(){
	bEnableSetupScreen = true;
};

void ofxScreenSaverWindow::disableSetupScreen(){
	bEnableSetupScreen = false;
};

