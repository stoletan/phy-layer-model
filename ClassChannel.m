classdef ClassChannel < handle
    properties (SetAccess = private) % Переменные из параметров
        % Нужно ли пропускать сигнал через канал
            isTransparent;
        % Переменная управления языком вывода информации для пользователя
            LogLanguage;
        % Параметры многолучевого канала
            Type;
            FadingChan;
        % Задержка по времени
            dt;
        % Задержка по частоте
            df;
        % Количество отсчетов RRC
            sps;
    end

    properties (SetAccess = private) % Вычисляемые переменные
        % Значение средней мощности модуляционного символа
            Ps;
        % Значение средней мощности модуляционного бита
            Pb;
        % Значение средней мощности информационного бита
            Pbd;
        % Значение задержки в канале в отсчетах
            MaxDelayInSamples
    end

    methods
        function obj = ClassChannel(Params, Objs, LogLanguage)
        % Конструктор
            % Выделим поля Params, необходимые для инициализации
                Channel = Params.Channel;
            % Инициализация значений переменных из параметров
                obj.isTransparent = Channel.isTransparent;
            % Переменная LogLanguage
                obj.LogLanguage = LogLanguage;
            % Вид канала
                obj.Type = Channel.Type;
            % Сдвиг во времени
                obj.dt = Channel.dt;
            % Сдвиг по частоте
                obj.df = Channel.df;
            % Отсчеты RRC
                obj.sps = Params.Sig.sps;
            % Тип канала
                FadingType = Channel.FadingType;
            % Частота дискретизации
                SampleRate = Channel.SampleRate;
            % Доплеровский сдвиг
                Doppler = Channel.Doppler;

            % Определим среднюю мощность модуляционного символа
                Const = Objs.Mapper.Constellation;
                obj.Ps = mean((abs(Const)).^2);

            % Определим среднюю мощность модуляционного бита
                obj.Pb = obj.Ps / Objs.Mapper.log2M;

            % Определим среднюю мощность информационного бита (энергия,
            % приходящаяся на информационный бит, оказывается больше, так
            % как используются проверочные биты)
            if Objs.Encoder.isTransparent
                obj.Pbd = obj.Pb;
            else
                obj.Pbd = obj.Pb / Objs.Encoder.Rate;
            end

            % Создание многолучевого канала 
            % Тип многолучевого канала: '' | 'EPA' | 'EVA' | 'ETU'
            if strcmp(obj.Type, 'Fading')
                switch FadingType
                    case 'EPA'
                        PathDelays = ...
                            [0, 30, 70, 90, 110, 190, 410]* 1e-9;
                        AvgPathGains = ...
                            [0.0, -1.0, -2.0, -3.0, -8.0, -17.2, -20.8];
                        Doppler = 5;
                    case 'EVA'
                        PathDelays = ...
                            [0, 30, 150, 310, 370, 710, 1090, 1730, ...
                            2510]* 1e-9;
                        AvgPathGains = ...
                            [0.0, -1.5, -1.4, -3.6, -0.6, -9.1, -7.0, ...
                            -12.0, -16.9];
                        Doppler = 70;
                    case 'ETU'
                        PathDelays = [0, 50, 120, 200, 230, 500, 1600, ...
                            2300, 5000]* 1e-9;
                        AvgPathGains = [-1.0, -1.0, -1.0, 0.0, 0.0, ...
                            0.0, -3.0, -5.0, -7.0];
                        Doppler = 300;
                end
                
                % Создаем объект канала
                obj.FadingChan = comm.RayleighChannel(...
                    'SampleRate',           SampleRate, ...
                    'PathDelays',           PathDelays, ...
                    'AveragePathGains',     AvgPathGains, ...
                    'NormalizePathGains',   true,...
                    'MaximumDopplerShift',  Doppler, ...
                    'PathGainsOutputPort',  true, ...
                    'RandomStream', 'mt19937ar with seed', ...
                    'Seed', 10);
                
                % Сохраняем задержку
                obj.MaxDelayInSamples = ...
                    round(max(PathDelays) * SampleRate);
            end
        end

        function [OutData, InstChannelParams] = Step(obj, InData, h2dB)
            if obj.isTransparent
                OutData = InData;
                InstChannelParams.Variance = 1;
                return
            end
            
            if strcmp(obj.Type, 'Fading')
                % % Создаём повторение сигнала - - - - - - - УБИВАЕТ
                % ЗАВИСИОМСТЬ ОТ ЦП (для OFDM) 
                % FilterPrefix = InData(end - obj.MaxDelayInSamples + 1 ...
                % : end);
                % FilterSuffix = InData(1 : obj.MaxDelayInSamples);
                % SignalToFilter = [FilterPrefix; InData; FilterSuffix];

                SignalToFilter = InData;
                
                % Пропускаем через канал
                [FilteredSignalLong, ~] = obj.FadingChan(SignalToFilter);

                % FadedSignal = FilteredSignalLong(...
                % obj.MaxDelayInSamples + 1 : ...
                % obj.MaxDelayInSamples + length(InData));
                FadedSignal = FilteredSignalLong;

                reset(obj.FadingChan);
                
            else % оставляем входнные данные нетронутыми
                FadedSignal = InData;
            end
   
            % Сформируем АБГШ
                Sigma = sqrt(obj.Pbd * 10^(-h2dB/10) / 2);
                InstChannelParams.Variance = 2*Sigma^2;
                Noise = randn(length(FadedSignal), 2) * [1; 1i] * Sigma;

            % Добавим его к сигналу
            % Сдвиг по частоте (по умолчанию сдвига нет)
                FreqShift = FadedSignal.*exp(1j*2*pi*obj.df/obj.sps...
                    *(0:length(FadedSignal)-1))';
            % Сдвиг по времени (по умолчанию сдвига нет)
                OutData = circshift(FreqShift, obj.dt*obj.sps) + Noise;
        end
     
    end
end