% Устанавливает параметры конфигурации. В случае, если параметр не будет
% указан, то используется значение по умолчанию, устанавленное в SetParams

Encoder.isTransparent = true;
Interleaver.isTransparent = true;
Mapper.isTransparent = true;
Sig.isTransparent = true;
Channel.isTransparent = true;

Source.NumBitsPerFrame = 38400 / 256 * log2(4) / 1 * 3;
Mapper.Type = 'PSK';
Mapper.ModulationOrder = 4;
Mapper.DecisionMethod = 'llr';
Encoder.Type = 'Conv';
Sig.isOFDM = true;
Channel.Type = 'Fading';
Channel.FadingType = 'EPA';
Common.NumOneIterFrames = 100;
Common.SaveFileName = 'OFDM EPA';
Common.SaveDirName = 'OFDM';

BER.h2dBInit = 0;
BER.MinNumErFrames = 10;
BER.MinNumErBits = 5 * 10^2;
BER.h2dBMax = 17.5;

% End of Params

Encoder.isTransparent = true;
Interleaver.isTransparent = true;
Mapper.isTransparent = false;
Sig.isTransparent = false;
Channel.isTransparent = false;

Source.NumBitsPerFrame = 38400 / 256 * log2(4) / 1 * 3;
Mapper.Type = 'PSK';
Mapper.ModulationOrder = 4;
Mapper.DecisionMethod = 'llr';
Encoder.Type = 'Conv';
Sig.isCDMA = true;
Sig.SpreadingFactor = 64;
Channel.Type = 'Fading';
Channel.FadingType = 'EPA';
Common.NumOneIterFrames = 100;
Common.SaveFileName = 'CDMA EPA';
Common.SaveDirName = 'CDMA';

BER.h2dBInit = 0;
BER.MinNumErFrames = 10;
BER.MinNumErBits = 5 * 10^2;
BER.h2dBMax = 17.5;