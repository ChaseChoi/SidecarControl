//
//  CGVirtualDisplay.h
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Private CoreGraphics API for creating virtual displays, mirroring the
/// interface used by BetterDummy/BetterDisplay.
@interface CGVirtualDisplay : NSObject

@property(readonly, nonatomic) unsigned int displayID;

- (BOOL)applySettings:(id)settings;
- (instancetype _Nullable)initWithDescriptor:(id)descriptor;

@end

@interface CGVirtualDisplayDescriptor : NSObject

@property(retain, nonatomic) id queue;
@property(retain, nonatomic) NSString *name;
@property(nonatomic) CGPoint whitePoint;
@property(nonatomic) CGPoint bluePrimary;
@property(nonatomic) CGPoint greenPrimary;
@property(nonatomic) CGPoint redPrimary;
@property(nonatomic) unsigned int maxPixelsHigh;
@property(nonatomic) unsigned int maxPixelsWide;
@property(nonatomic) CGSize sizeInMillimeters;
@property(nonatomic) unsigned int serialNum;
@property(nonatomic) unsigned int productID;
@property(nonatomic) unsigned int vendorID;

- (instancetype)init;

@end

@interface CGVirtualDisplayMode : NSObject

- (instancetype _Nullable)initWithWidth:(unsigned int)width
                                 height:(unsigned int)height
                            refreshRate:(double)refreshRate;

@end

@interface CGVirtualDisplaySettings : NSObject

@property(nonatomic) unsigned int hiDPI;
@property(retain, nonatomic) NSArray *modes;

- (instancetype)init;

@end

NS_ASSUME_NONNULL_END
