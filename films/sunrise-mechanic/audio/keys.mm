#import <AVFoundation/AVFoundation.h>
#include <vector>
#include <algorithm>
// Offline General MIDI concert piano. No system output node is started.
int main(){ @autoreleasepool {
    const int frames=48000*30;
    auto synth=[AVAudioUnitSampler new];
    auto engine=[AVAudioEngine new];
    [engine attachNode:synth];
    auto format=[[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000 channels:2];
    NSError *e=nil;
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 270000
    if(@available(macOS 27.0,*)){
        if(![engine connect:synth to:engine.mainMixerNode format:format error:&e]){
            NSLog(@"mixer %@",e);return 1;
        }
    }else{
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        [engine connect:synth to:engine.mainMixerNode format:format];
#pragma clang diagnostic pop
    }
#else
    [engine connect:synth to:engine.mainMixerNode format:format];
#endif
    auto bank=[NSURL fileURLWithPath:@"/System/Library/Components/CoreAudio.component/Contents/Resources/gs_instruments.dls"];
    if(![synth loadSoundBankInstrumentAtURL:bank program:0 bankMSB:0x79 bankLSB:0 error:&e]){
        NSLog(@"bank %@",e);return 1;
    }
    if(![engine enableManualRenderingMode:AVAudioEngineManualRenderingModeOffline format:format maximumFrameCount:512 error:&e]){
        NSLog(@"format %@",e);return 1;
    }
    auto buf=[[AVAudioPCMBuffer alloc]initWithPCMFormat:format frameCapacity:512];
    [engine prepare];
    if(![engine startAndReturnError:&e]){NSLog(@"start %@",e);return 1;}
    [synth sendController:91 withValue:0 onChannel:0];
    [synth sendController:93 withValue:0 onChannel:0];
    [synth sendController:7 withValue:112 onChannel:0];
    int a,num,v,retries=0;
    std::vector<float> y(frames*2);
    for(int now=0;now<frames;){
        if(scanf("%d %d %d",&a,&num,&v)!=3)a=frames;
        a=std::min(a,frames);
        while(now<a){
            auto status=[engine renderOffline:std::min(512,a-now) toBuffer:buf error:&e];
            if(status==AVAudioEngineManualRenderingStatusError){NSLog(@"render %@",e);return 1;}
            if(status!=AVAudioEngineManualRenderingStatusSuccess||!buf.frameLength){
                if(++retries>256)return 2;
                continue;
            }
            retries=0;
            int n=buf.frameLength;
            for(int i=0;i<n;i++){
                y[2*now]=buf.floatChannelData[0][i];y[2*now+1]=buf.floatChannelData[1][i];now++;
            }
        }
        if(a<frames){if(v>0)[synth startNote:num withVelocity:v onChannel:0];else [synth stopNote:num onChannel:0];}
    }
    [engine stop];
    fwrite(y.data(),sizeof(float),y.size(),stdout);
}}
