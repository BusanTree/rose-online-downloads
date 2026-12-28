// No image is embedded. Read only the local bytes given by the app on launch.
#import <AppKit/AppKit.h>
#import <ImageIO/ImageIO.h>
void rose_dock_image(const unsigned char *bytes, unsigned long length) {
    @autoreleasepool {
        if (!bytes || !length || length > 4194304) return;
        NSData *data = [NSData dataWithBytes:bytes length:length];
        dispatch_async(dispatch_get_main_queue(), ^{
            @autoreleasepool {
                if (!NSApp) return;
                CGImageSourceRef src = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
                if (!src) return;
                size_t count = CGImageSourceGetCount(src), best = 0, width = 0;
                for (size_t i=0; i<count && i<64; ++i) {
                    NSDictionary *p = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, i, NULL));
                    NSUInteger w = [p[(__bridge NSString *)kCGImagePropertyPixelWidth] unsignedIntegerValue];
                    NSUInteger h = [p[(__bridge NSString *)kCGImagePropertyPixelHeight] unsignedIntegerValue];
                    if (w == h && w >= 16 && w <= 1024 && w > width) { best=i; width=w; }
                }
                if (width) {
                    CGImageRef cg = CGImageSourceCreateImageAtIndex(src, best, NULL);
                    if (cg) {
                        NSImage *icon = [[NSImage alloc] initWithCGImage:cg size:NSMakeSize(128,128)];
                        if (icon.isValid) [NSApp setApplicationIconImage:icon];
                        CGImageRelease(cg);
                    }
                }
                CFRelease(src);
            }
        });
    }
}
