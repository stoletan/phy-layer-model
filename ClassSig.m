classdef ClassSig < handle
    properties (SetAccess = private) % Переменные из параметров
        % Нужно ли выполнять формирование сигнала и выполнять его обработку
        % при приёме
            isTransparent;
        % Переменная управления языком вывода информации для пользователя
            LogLanguage;
        % Флаг OFDM
            isOFDM
        % Параметры OFDM
            Nfft;
            LenCp;
            NumPilots;
            PilotModulationOrder;
            NumGuardBands;
        % Параметры эквалайзера
            EqType;
            InterpMethod;
        % Параметры канаlа
            ChannelType;
        % Флаг RRC
            isRRC;
        % Параметры RRC
            beta;
            span;
            sps;
        % Флаг CDMA
            isCDMA;
        % Коэффициент расширения (SF)
            SpreadingFactor;
        % Номер строки Адамара для данных
            DataCodeIndex;
        % Номер строки Адамара для пилотов
            PilotCodeIndex;
        % Номер скремблирующей последовательности
            ScramblingCodeNum;
            ChanType;
            isScramb;
            NumRays;
    end

    properties (SetAccess = private) % Вычисляемые переменные
        % Индексы поднесущих для данных
            DataIndices;
        % Индексы поднесущих для пилотов
            PilotIndices;
        % Количество поднесущих с данными
            NumDataCarriers;
        % Матрица с пилотами
            PilotMatrix;
        % Количество переданных символов
            NumPerSymbol;
        % Импульсная характеристика формирующего фильтра
            h;
        % Последовательности расширения (строки матрицы Адамара)
            DataSpreadingSequence;
            PilotSpreadingSequence;
        % Скремблирующая последовательность (длиной 38400)
            ScramblingSequence;
        % Число символов в одном кадре (38400 / SF)
            NumSymsPerFrame;
        % Длина кадра в чипах (константа 38400)
            FrameLenChips;
    end

    methods
        function obj = ClassSig(Params, LogLanguage) % Конструктор
            % Выделим поля Params, необходимые для инициализации
                Sig  = Params.Sig;
            % Инициализация значений переменных из параметров
                obj.isTransparent = Sig.isTransparent;
            % Переменная LogLanguage
                obj.LogLanguage = LogLanguage;
            % Флаг OFDM
                obj.isOFDM = Sig.isOFDM;
            % Флаг RRC
                obj.isRRC = Sig.isRRC;
            % Флаг CDMA
                obj.isCDMA = Sig.isCDMA;
            %% Работаем с OFDM
            if obj.isOFDM
                
                obj.ChannelType = Params.Channel.Type;
                obj.Nfft = Sig.Nfft;
                obj.LenCp = Sig.Nfft*Sig.Cp;
                obj.NumPilots = Sig.NumPilots;
                obj.PilotModulationOrder = Sig.PilotModulationOrder;
                obj.NumGuardBands = Sig.NumGuardBands;
                obj.EqType = Params.Sig.EqType;
                obj.InterpMethod = Params.Sig.InterpMethod;
                
                % Защитные индексы
                AllIndices = (1:obj.Nfft); % 1 - DC
                GuardLeft = 2 + obj.NumGuardBands;
                GuardRight = obj.Nfft - obj.NumGuardBands + 1;
                
                % Активные индексы
                ActiveIndices = AllIndices(GuardLeft:GuardRight);
                
                % Пилотные индексы
                NumActiveCarriers = length(ActiveIndices);
                PilotSpacing = floor(NumActiveCarriers / obj.NumPilots);
                if PilotSpacing < 1
                    PilotSpacing = 1; 
                end
                PilotPositionsInActive = (1:PilotSpacing:NumActiveCarriers);
                if length(PilotPositionsInActive) > obj.NumPilots
                    PilotPositionsInActive = PilotPositionsInActive(1:obj.NumPilots);
                end
                
                obj.PilotIndices = ActiveIndices(PilotPositionsInActive);
                
                % Информационные индексы
                obj.DataIndices = ActiveIndices;
                obj.DataIndices(PilotPositionsInActive) = [];
                obj.NumDataCarriers = length(obj.DataIndices);

                if obj.NumDataCarriers == 0
                    if strcmp(obj.LogLanguage, 'Russian')
                        error('Нет несущих для передачи данных. Уменьшите количество защитных полос или пилотов.');
                    else
                        error('No data carriers available. Reduce the number of guard bands or pilots.');
                    end
                end

                
                NumSourceBits = Params.Source.NumBitsPerFrame;
                
                % Учитываем, что кодер изменит это количество
                if ~Params.Encoder.isTransparent
                    % Если кодер включен, делим на скорость, чтобы получить число бит ПОСЛЕ кодера
                    NumEncodedBits = NumSourceBits / Params.Encoder.Rate;
                else
                    NumEncodedBits = NumSourceBits;
                end
        
                log2Mapper = log2(Params.Mapper.ModulationOrder);
                MaxNumDataSymbols = ceil(NumEncodedBits / log2Mapper);
                
                MaxNumOfdmSymbols = ceil(MaxNumDataSymbols / obj.NumDataCarriers);

                log2Pilot = log2(obj.PilotModulationOrder);
                NumPilotBits = log2Pilot * obj.NumPilots * MaxNumOfdmSymbols;
                
                PilotBits = randi([0 1], NumPilotBits, 1); 
                PilotsLinear = pskmod(PilotBits, ...
                    obj.PilotModulationOrder, 0, 'InputType', 'bit');                     
                obj.PilotMatrix = reshape(PilotsLinear, ...
                    obj.NumPilots, MaxNumOfdmSymbols);
            end
            
            %% Работаем с RRC
            if obj.isRRC
                % Определяем параметры
                obj.beta = Sig.beta;
                obj.span = Sig.span;
                obj.sps = Sig.sps;
                
                % Создаем импульсную характеристику
                obj.h = rcosdesign(obj.beta,obj.span,obj.sps);
            end
            
            %% Работаем с CDMA

            if obj.isCDMA
                % Считываем параметры
                obj.SpreadingFactor = Sig.SpreadingFactor;
                obj.DataCodeIndex = Sig.DataCodeIndex;
                obj.PilotCodeIndex = Sig.PilotCodeIndex;
                obj.ChanType = Params.Channel.Type;
                obj.isScramb = Sig.isScramb;
                obj.NumRays = Sig.NumRays;
                
                % Константа стандарта UMTS
                obj.FrameLenChips = 38400;

                obj.NumSymsPerFrame = obj.FrameLenChips / obj.SpreadingFactor;

                % Формирование каналообразующих кодов (Hadamard)
                % Делим на sqrt(SF) для сохранения энергии
                % Когда символы умножаются на строки матрицы Адамара то их
                % энергия увеличивается в количество, равное длине строки
                % матрицы Адамара
                BroadeningMat = hadamard(obj.SpreadingFactor) / sqrt(obj.SpreadingFactor);
                obj.DataSpreadingSequence = BroadeningMat(obj.DataCodeIndex, :);
                obj.PilotSpreadingSequence = BroadeningMat(obj.PilotCodeIndex, :);
                
                if obj.isScramb
                    obj.ScramblingCodeNum = Sig.ScramblingCodeNum;
                    % Формирование скремблирующей последовательности
                    % Используем внешнюю функцию GenScrCode
                    RawScrCode = GenScrCode(obj.ScramblingCodeNum);
                    
                    % модуль каждого элемента scrCode равен sqrt(2)
                    % если это не учесть, после скремблирования созвездие разъедется 
                    % и требуемые области принятия решений сместятся, поэтому делим на sqrt(2)
                    % Корень из 2, потому что скремблер имеет кам4 созвездие,
                    % т.е энергия каждого символа 2
                    obj.ScramblingSequence = RawScrCode / sqrt(2);
                end
            end
        end

        function OutData = StepTx(obj, InData)
            if obj.isTransparent
                OutData = InData;
                return
            end
            
            %% Работаем с OFDM
            if obj.isOFDM
                % Сохраняем количество переданных символов
                obj.NumPerSymbol = length(InData);
    
                % Преобразовываем данные в матрицу
                NumOfdmSymbols = ceil(length(InData) / obj.NumDataCarriers);
                PaddedData = [InData; zeros(NumOfdmSymbols * obj.NumDataCarriers - length(InData), 1)];
                DataMatrix = reshape(PaddedData, obj.NumDataCarriers, NumOfdmSymbols);
            
                % Формируем OFDM сетку
                FftGrid = zeros(obj.Nfft, NumOfdmSymbols);
                FftGrid(obj.DataIndices, :) = DataMatrix;
                CurrentPilots = obj.PilotMatrix(:, 1:NumOfdmSymbols);
                FftGrid(obj.PilotIndices, :) = CurrentPilots;
    
                % IFFT
                OfdmTimeMatrix = ifft(FftGrid , obj.Nfft, 1) * sqrt(obj.Nfft);
                
                % Циклический префикс
                OfdmWithCp = [OfdmTimeMatrix(end - obj.LenCp + 1 : end, :); OfdmTimeMatrix];
            
                % Поток
                OutData = reshape(OfdmWithCp, [], 1);
            end

            %% Работаем с RRC
            if obj.isRRC
                % Формирующий филтр
                OutData = upfirdn(InData, obj.h, obj.sps);
            end

            %% Работаем с CDMA
            if obj.isCDMA
                % Определяем количество кадров
                NumSyms = length(InData);
                NumFrames = NumSyms / obj.NumSymsPerFrame; 
                if floor(NumFrames) ~= NumFrames
                     error('Input data length must be a multiple of symbols per frame');
                end

                % Расширение данных (Spreading)
                % InData - вектор-столбец, транспонируем для kron
                % произведение Кронекера - декартово произведение множеств
                % элементов, образованных матрицами
                % переводя на русский - каждый элемент InData уножается на весь
                % DataSpreadingSequence и такие произведения выстраиваются друг за
                % другом
                SpreadData = kron(InData.', obj.DataSpreadingSequence);
                
                % Расширение пилотов
                % Пилоты - всегда единицы
                PilotSyms = ones(1, NumSyms);
                SpreadPilots = kron(PilotSyms, obj.PilotSpreadingSequence);
                
                % Суммирование (наложение кодов)
                SumSignal = SpreadData + SpreadPilots;
                
                if obj.isScramb
                    % Скремблирование
                    % Повторяем скремблирующую последовательность для всех кадров
                    FullScramblingSequence = repmat(obj.ScramblingSequence, 1, NumFrames);
                    
                    % Поэлементное перемножение
                    ScrambledSignal = SumSignal .* FullScramblingSequence;
                else
                    ScrambledSignal = SumSignal;
                end
                
                % Имитация непрерывной передачи
                % Добавляем копию сигнала в начало и конец (утроение длины),
                % чтобы избежать краевых эффектов в канале и Rake-приемнике
                OutDataRow = [ScrambledSignal, ScrambledSignal, ScrambledSignal];
                
                % Возвращаем вектор-столбец
                OutData = OutDataRow.';
            end

            if ~(obj.isCDMA || obj.isRRC || obj.isOFDM)
                OutData = InData;
            end
        end

        function OutData = StepRx(obj, InData, InstChannelParams)
            if obj.isTransparent
                OutData = InData;
                return
            end

            %% Работаем с OFDM
            if obj.isOFDM
                % В матрицу
                NumSamplesPerSymbol = obj.Nfft + obj.LenCp;
                NumOfdmSymbols = length(InData) / NumSamplesPerSymbol;
                OfdmWithCpMatrix = reshape(InData, NumSamplesPerSymbol, NumOfdmSymbols);
    
                % Удаляем ЦП
                OfdmTimeMatrix = OfdmWithCpMatrix(obj.LenCp + 1 : end, :);
    
                % FFT
                OfdmFreqMatrix  = fft(OfdmTimeMatrix, obj.Nfft, 1) / sqrt(obj.Nfft);
                
                if strcmp(obj.ChannelType, 'Fading')
    
                    CurrentPilots = obj.PilotMatrix(:, 1:NumOfdmSymbols);
                    % Оценка пилотов
                    ReceivedPilots = OfdmFreqMatrix(obj.PilotIndices, :);
                    HestPilots = ReceivedPilots ./ CurrentPilots;
                    
                    % Интерполяция
                    HestFull = zeros(obj.Nfft, NumOfdmSymbols);
                    for i = 1:NumOfdmSymbols
                        HestFull(:, i) = interp1(obj.PilotIndices, HestPilots(:, i), ...
                                                 (1:obj.Nfft), obj.InterpMethod, 'extrap');
                    end
                    
                    % Эквалайзер
                    ReceivedData = OfdmFreqMatrix(obj.DataIndices, :);
                    HestData = HestFull(obj.DataIndices, :);
                    
                    % Тип эквалайзера
                    if strcmp(obj.EqType, 'ZF')
                        EqualizedData = ReceivedData ./ HestData;
                        ProblemIndices = isnan(EqualizedData) | isinf(EqualizedData);
                        EqualizedData(ProblemIndices) = 0;
                    elseif strcmp(obj.EqType, 'MMSE')
                        EqualizedData = ReceivedData .* (conj(HestData) ./ ...
                            (InstChannelParams.Variance + abs(HestData).^2));
                    end
                else
                    EqualizedData = OfdmFreqMatrix(obj.DataIndices, :);
                end
                
               OutDataWithPadding = reshape(EqualizedData, [], 1);
    
               OutData = OutDataWithPadding(1:obj.NumPerSymbol);
           end

           %% Работаем с RRC
           if obj.isRRC
                % Согласованный фильтр
                matchedFilter = upfirdn(InData, conj(fliplr(obj.h)));
                OutData = matchedFilter(obj.span*obj.sps+1 : obj.sps: ...
                    end - obj.sps*obj.span);
           end
            
            %% Работаем с CDMA          
            if obj.isCDMA
                
                % Общая подготовка: выделяем центральную часть сигнала
                % (так как в Tx мы его утраивали)
                TotalLen = length(InData);
                FrameLenSamples = obj.NumSymsPerFrame * obj.SpreadingFactor;
                
                % Нам нужна центральная треть сигнала
                CenterStart = TotalLen / 3 + 1;
                CenterEnd = TotalLen / 3 * 2;
                
                RxCenter = InData(CenterStart : CenterEnd);
                
                % АБГШ
                if strcmp(obj.ChanType, 'AWGN')

                    if obj.isScramb
                        % Дескремблирование
                        % Просто снимаем скремблинг, предполагая идеальную
                        % синхронизацию
                        NumFramesUseful = length(RxCenter) / FrameLenSamples;
                        % Дескремблируем целиком
                        FullScramblingSeq = repmat(obj.ScramblingSequence, ...
                            1, NumFramesUseful);

                        % Приведем к одному виду
                        RxCenterTransp = RxCenter.'; 
                        Descrambled = RxCenterTransp .* conj(FullScramblingSeq);
                    else
                        Descrambled = RxCenterTransp;
                    end
                    
                    % Сжатие (Despreading)
                    % Преобразуем в матрицу [SF x NumSyms]
                    DescrambledReshaped = reshape(Descrambled, ...
                        obj.SpreadingFactor, []);
                    % Свертка с кодом данных
                    % Код данных (DataSpreadingSequence) * Сигнал
                    RxSyms = sum(DescrambledReshaped .* ...
                        obj.DataSpreadingSequence.', 1);
                    
                    % В АБГШ пилоты не нужны, эквалайзер не нужен
                    OutData = RxSyms.';
                    
                % FADING
                elseif strcmp(obj.ChanType, 'Fading')
                    
                    % Сдвиги
                    Shifts = (-15:15).';

                    NumFramesToProcess = length(RxCenter)/obj.FrameLenChips;
                    
                    FrameEq = [];
                    for i = 1:NumFramesToProcess

                        % Индексы iго кадра
                        RxFrameIdx = CenterStart + ((i-1)*obj.FrameLenChips: ...
                            i*obj.FrameLenChips-1);
                        % Сдвиг
                        ShiftsIdx = RxFrameIdx + Shifts;
                        % Принятое со сдвигами
                        RxShifts = InData(ShiftsIdx);

                        if obj.isScramb
                            % Дескрембл
                            DescrambledShifts = RxShifts .* conj( ...
                                obj.ScramblingSequence);
                        else
                            DescrambledShifts = RxShifts;
                        end
                        
                        DescrambledReshaped = reshape( ...
                            DescrambledShifts.', obj.SpreadingFactor, []).';
                        
                        % поскольку мы пока не проводили демодуляцию, 
                        % мы понятия не имеем, какие данные передаются в
                        % подканале, заданном DataSpreadingSequence. 
                        % Вытащим пилоты
                        PilotsRx = sum(DescrambledReshaped .* ...
                            obj.PilotSpreadingSequence, 2);

                        % Теперь для каждого сдвига выделим numSymsPerFrame
                        % пилотов получим массив, где каждая строка 
                        % соответствует своему сдвигу.
                        % Элементы строки - пилоты для данного сдвига
                        PilotsRxReshaped = reshape(PilotsRx, ...
                            obj.NumSymsPerFrame, []).';
                        
                        % Для когерентного накопления выделим средний набег
                        % фазы за время распространения сигнала
                        PilotsFreqOffset = ...
                            angle(PilotsRxReshaped(:, 2:end) .* ...
                            conj(PilotsRxReshaped(:, 1:end-1)));
                        % Сделаем это для всех рассматриваемых сдвигов
                        PilotsFreqOffset = mean(PilotsFreqOffset, 2);
                        
                        % Компенсируем фазовый сдвиг
                        PilotsPhaseSynced = ...
                            PilotsRxReshaped .* exp(-1i * ...
                            PilotsFreqOffset * (1:obj.NumSymsPerFrame));
                        
                        % Когерентно накопим пилоты - получаем rake-pattern
                        RakePatternPhaseShift = abs(sum(PilotsPhaseSynced, 2));
                        % Когерентно накопим пилоты - получаем rake-pattern
                        RakePatternWithOutCompensation = abs(sum(PilotsRxReshaped, 2));
                        
                        
                        isPlotRakePattern = false;
                        if isPlotRakePattern
                            figure();
                            subplot(2,1,1)
                            stem(Shifts, RakePatternWithOutCompensation, 'filled', 'LineWidth', 2, 'MarkerSize', 15);
                            grid minor;
                            title("Rake pattern without compensation", 'FontSize', 24)
                            xlabel("Shift, samples", 'FontSize', 20); 
                            ylabel("Ray power, conventional units", 'FontSize', 20);
                            subplot(2,1,2)
                            stem(Shifts, RakePatternPhaseShift, 'filled', 'LineWidth', 2, 'MarkerSize', 15);
                            grid minor;
                            title("Rake pattern with compensation", 'FontSize', 24)
                            xlabel("Shift, samples", 'FontSize', 20); 
                            ylabel("Ray power, conventional units", 'FontSize', 20);
                        end

                        % Выбираем N лучших лучей
                        [~, SortedIndices] = sort(RakePatternPhaseShift, 'descend');
                        SelectedRayIndices = SortedIndices(1:obj.NumRays);

                        % Сумма (Signal * conj(Pilot))
                        CombinedSignal = 0;
                        % Сумма квадратов модулей пилотов (для нормировки)
                        TotalChannelEnergy = 0;
                        
                        for k = 1:obj.NumRays

                            RayIdx = SelectedRayIndices(k);

                            % Выделение луча
                            RayDataRaw = DescrambledShifts(RayIdx, :);
                            
                            % Вытащим полезные данные
                            RayReshaped = reshape(RayDataRaw, obj.SpreadingFactor, []).';
                            RaySyms = sum(RayReshaped .* obj.DataSpreadingSequence, 2).';

                            % БЕРЕМ СЫРОЙ ПИЛОТ
                            % Он содержит ту же частотную ошибку, что и 
                            % данные. Умножение на его сопряжение уберет 
                            % и фазу канала, и частотный сдвиг.
                            CurrentPilot = PilotsRxReshaped(RayIdx, :);

                            % Умножаем символ на сопряженный канал.
                            % Это компенсирует фазу и взвешивает амплитуду.
                            RayWeighted = RaySyms .* conj(CurrentPilot);
                            
                            % Накапливаем результат
                            CombinedSignal = CombinedSignal + RayWeighted;
                            
                            % Накапливаем энергию для нормировки
                            TotalChannelEnergy = TotalChannelEnergy + abs(CurrentPilot).^2;
                        end

                        % Приводим амплитуду к 1, деля на полную энергию всех собранных лучей.
                        FrameSymsEq = CombinedSignal ./ (TotalChannelEnergy);
                        

                        FrameEq =  [FrameEq; FrameSymsEq.'];                  
                    end

                    OutData = FrameEq;
                end
            end
        
            if ~(obj.isCDMA || obj.isRRC || obj.isOFDM)
                OutData = InData;
            end
        end
        
    end
end