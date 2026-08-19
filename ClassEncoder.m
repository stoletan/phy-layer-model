classdef ClassEncoder < handle
    properties (SetAccess = private) % Переменные из параметров
        % Нужно ли выполнять кодирование и декодирование
            isTransparent;
        % Тип кодирования
            Type;
        % Метод приянтия решений
            DecisionMethod;
        % Скорость свертки
            Rate;
        % Переменная управления языком вывода информации для пользователя
            LogLanguage;
    end

    properties (SetAccess = private) % Вычисляемые переменные
        % Решетка
            trellis;
        % Глубина трассировки
            tbdepth;
        % Конфигурация кодера LDPC
            EncCfg;
        % Конфигурация декодера LDPC
            DecCfg;
        % LDPC codes from DVB-S.2 standard
            DVBS2;
    end

    methods
        function obj = ClassEncoder(Params, LogLanguage) % Конструктор
            % Выделим поля Params, необходимые для инициализации
                Encoder  = Params.Encoder;
            % Инициализация значений переменных из параметров
                obj.isTransparent = Encoder.isTransparent;
                obj.Type = Encoder.Type;
                obj.DecisionMethod = Encoder.DecisionMethod;
                obj.Rate = Encoder.Rate;
                obj.LogLanguage = LogLanguage;
            % Определение типа кодировки
                if strcmp(obj.Type, 'Conv')
                    conLength = 7;
                    obj.trellis  = poly2trellis(conLength,[171 133]);
                    obj.Rate = obj.trellis.numInputSymbols/obj.trellis.numOutputSymbols;
                    if obj.Rate == 1/2
                        obj.tbdepth = 5 * (conLength-1);
                    end
                elseif strcmp(obj.Type, 'LDPC')
                    % Определение параметров LDPC
                    obj.DVBS2 = dvbs2ldpc(obj.Rate);
                    % Создание конфигураций
                    obj.EncCfg = ldpcEncoderConfig(obj.DVBS2);
                    obj.DecCfg = ldpcDecoderConfig(obj.DVBS2);
                end      
        end

    % Кодирование
        function OutData = StepTx(obj, InData)
            if obj.isTransparent
                OutData = InData;
                return
            end
        
        % Если есть Encoder, то кодируем
            if strcmp(obj.Type, 'Conv')
                OutData = convenc(InData,obj.trellis);
            elseif strcmp(obj.Type, 'LDPC')
                OutData = ldpcEncode(InData, obj.EncCfg);
            end

        end

    % Декодирование
        function OutData = StepRx(obj, InData)
            if obj.isTransparent
                OutData = InData;
                return
            end
           
            if strcmp(obj.Type, 'Conv')
            % Если есть Encoder, то декодируем, в зависимости от решения
                if strcmp(obj.DecisionMethod, 'hard')
                        % Для Hard decision демодулятора
                        % InData: бинарные данные [0, 1]
                        OutData = vitdec(InData, obj.trellis, obj.tbdepth, ...
                                       'trunc', 'hard'); % точно правильно
                else
                    OutData = vitdec(InData, obj.trellis, obj.tbdepth,...
                        'trunc', 'unquant');
                end
            elseif strcmp(obj.Type, 'LDPC')
                % LDPC декодирование с 50 итерациями
                OutData = ldpcDecode(InData, obj.DecCfg, 20);
            end
        end

    end
end
