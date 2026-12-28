#import <AppKit/AppKit.h>
#import <OpenGL/gl3.h>
#import <ScreenSaver/ScreenSaver.h>

static void check(BOOL condition, NSString *message) {
    if (!condition) {
        NSLog(@"FAIL: %@", message);
        exit(1);
    }
}

static NSWindow *previewWindow(Class saverClass, NSRect frame) {
    NSWindow *window = [[NSWindow alloc] initWithContentRect:frame
        styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    window.releasedWhenClosed = NO;
    window.contentView = [[saverClass alloc] initWithFrame:NSMakeRect(0, 0, frame.size.width, frame.size.height)
                                                isPreview:YES];
    [window orderFrontRegardless];
    return window;
}

static void verifyFrame(NSWindow *window) {
    ScreenSaverView *saver = (ScreenSaverView *)window.contentView;
    [window orderFrontRegardless];
    [saver animateOneFrame];
    check(saver.subviews.count == 1, @"Expected one drawable");
    NSOpenGLView *drawable = (NSOpenGLView *)saver.subviews.firstObject;
    check([drawable isKindOfClass:NSOpenGLView.class], @"Expected an OpenGL drawable");

    NSOpenGLContext *previous = NSOpenGLContext.currentContext;
    [drawable.openGLContext makeCurrentContext];
    const NSRect framebuffer = drawable.wantsBestResolutionOpenGLSurface
        ? [drawable convertRectToBacking:drawable.bounds] : drawable.bounds;
    const GLint x = (GLint)NSMidX(framebuffer) - 4;
    const GLint y = (GLint)NSMidY(framebuffer) - 4;
    GLubyte pixels[8 * 8 * 4] = {0};
    GLenum lastError = GL_NO_ERROR;
    BOOL colored = NO;
    // Depending on AppKit's composition timing, the presented frame can be in either buffer.
    const GLenum buffers[] = {GL_FRONT, GL_BACK};
    for (size_t b = 0; b < sizeof(buffers) / sizeof(buffers[0]); ++b) {
        glReadBuffer(buffers[b]);
        glReadPixels(x, y, 8, 8, GL_RGBA, GL_UNSIGNED_BYTE, pixels);
        lastError = glGetError();
        if (lastError != GL_NO_ERROR) continue;
        for (size_t i = 0; i < sizeof(pixels); i += 4) {
            if (pixels[i] > 8 || pixels[i + 1] > 8 || pixels[i + 2] > 8) {
                colored = YES;
                break;
            }
        }
        if (colored) break;
    }
    if (previous) [previous makeCurrentContext];
    else [NSOpenGLContext clearCurrentContext];
    check(colored, [NSString stringWithFormat:@"No rendered color in the sample area (GL error 0x%x)", lastError]);
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        check(argc == 2, @"Usage: drawable-smoke /path/to/ScreenSaverOF.saver");
        [NSApplication sharedApplication];
        check(NSScreen.mainScreen != nil, @"Run in a logged-in macOS display session");

        NSBundle *bundle = [NSBundle bundleWithPath:@(argv[1])];
        NSError *error = nil;
        check([bundle loadAndReturnError:&error], error.localizedDescription ?: @"Could not load saver bundle");
        Class saverClass = bundle.principalClass;
        check([saverClass isSubclassOfClass:ScreenSaverView.class], @"Bundle principal class");
        const NSRect screen = NSScreen.mainScreen.visibleFrame;
        NSWindow *first = previewWindow(saverClass, NSMakeRect(NSMinX(screen) + 20, NSMidY(screen), 220, 140));
        NSWindow *second = previewWindow(saverClass, NSMakeRect(NSMinX(screen) + 260, NSMidY(screen), 220, 140));
        ScreenSaverView *firstSaver = (ScreenSaverView *)first.contentView;
        ScreenSaverView *secondSaver = (ScreenSaverView *)second.contentView;
        [firstSaver startAnimation];
        [secondSaver startAnimation];
        verifyFrame(first);
        verifyFrame(second);
        [first setContentSize:NSMakeSize(240, 150)];
        verifyFrame(first);
        [first orderOut:nil];
        [firstSaver animateOneFrame];
        check(firstSaver.subviews.count == 0, @"An invisible window should release its drawable");
        [firstSaver animateOneFrame];
        check(firstSaver.subviews.count == 0, @"Hidden callbacks should stay idle");
        verifyFrame(second);
        verifyFrame(first);
        [firstSaver stopAnimation];
        check(firstSaver.subviews.count == 0, @"The stopped view should release its drawable");
        verifyFrame(second);
        [firstSaver startAnimation];
        verifyFrame(first);
        [firstSaver stopAnimation];
        [secondSaver stopAnimation];
        [first close];
        [second close];
        NSLog(@"PASS: both previews presented pixels, including after resize and restart");
    }
}
