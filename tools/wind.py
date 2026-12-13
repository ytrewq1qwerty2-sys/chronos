"""Original loopable filtered noise for CHRONOS, no recordings."""
import random, math, wave, array
random.seed(1941)
with wave.open('Godot/art/wind.wav','w') as f:
    f.setparams((1,2,16000,0,'NONE',''))
    a=b=c=0
    data=array.array('h')
    for i in range(240000):
        t=i/240000
        a+=.12*(random.uniform(-1,1)-a)
        b+=.035*(a-b)
        c+=.012*(b-c)
        gust=.7+.2*math.cos(4*math.pi*t)+.1*math.sin(10*math.pi*t)
        fade=min(1,t*120,(1-t)*120)
        data.append(int((b-c+.09*a)*gust*fade*23500))
    f.writeframes(data.tobytes())
# A short, softly pulsed loop of snow crunch under the sled runners.
with wave.open('Godot/art/runners.wav','w') as f:
    f.setparams((1,2,16000,0,'NONE',''))
    data=array.array('h')
    last=0
    for i in range(53760):
        t=i/16000
        last+=.44*(random.uniform(-1,1)-last)
        fade=min(1,i/900,(53759-i)/900)
        pulse=.15+.85*math.sin(math.pi*t/.56)**8
        data.append(int(last*fade*pulse*4900))
    f.writeframes(data.tobytes())
