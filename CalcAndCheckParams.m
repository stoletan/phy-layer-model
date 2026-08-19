function Params = CalcAndCheckParams(inParams, LogLanguage)
%
% В этой функции можно проверять правильность установки комбинаций
% параметров и/или выполнять расчёт параметров одного класса, зависящих от
% параметров других классов, важно при этом понимать, что функция
% CalcAndCheckParams вызывается до создания объектов, т.е. до вызова
% конструкторов. 

% Пересохраним входные данные
    Params = inParams;
    
% Если в модели отключено декодирование, то в демодуляторе нужно
% принудительно установить режим вынесения жёстких решений, иначе не
% удастся выполнить сравнение полученной и переданной информации
    if Params.Encoder.isTransparent
        Params.Mapper.DecisionMethod = 'bit';
    end
    
    % Соответсвие методов принятия решений демодулятор - декодер
    if strcmp(Params.Mapper.DecisionMethod, 'bit')
        Params.Encoder.DecisionMethod = 'hard';
    else
        Params.Encoder.DecisionMethod = 'soft';
    end

    % MODCOD для LDPC. Параметры скорости установлены согласно 
    if ~Params.Encoder.isTransparent && strcmp(Params.Encoder.Type, 'LDPC')
        switch Params.Mapper.MODCOD
            case {1}
                Params.Mapper.Type = 'PSK';
                Params.Mapper.ModulationOrder = 4;
            case {2}
                Params.Mapper.Type = 'PSK';
                Params.Mapper.ModulationOrder = 8;
            case {3}
                Params.Mapper.Type = 'APSK';
                Params.Mapper.ModulationOrder = 16;
                Params.Mapper.RingPoints = [4, 12]; 
                Params.Mapper.RingRadius = [1.0, 2.62];
                Params.Mapper.RingPhase = [0, 0];
            case {4}
                Params.Mapper.Type = 'APSK';
                Params.Mapper.ModulationOrder = 32;
                Params.Mapper.RingPoints = [4, 12]; 
                Params.Mapper.RingRadius = [1.0, 2.62];
                Params.Mapper.RingPhase = [0, 0];
        end
        % Меняем количество входных битов, чтобы подходили под стандарт DVB
        % 64800 - длина блока
        Params.Source.NumBitsPerFrame = 64800 * Params.Encoder.Rate;
        fprintf('Количество входных битов в кадре поменялось на %d\n', Params.Source.NumBitsPerFrame)
        % Добавляем переменные для перемежителя
        Params.Interleaver.Rate = Params.Encoder.Rate;
    end

    % Порядок модуляции для перемежителя
    Params.Interleaver.ModulationOrder = Params.Mapper.ModulationOrder;

    % Проверка того, что в модулятор поступает число бит, делящееся на log2(M)
% (чтобы битов было кратно, когда будем разбивать на группы)
    % Как вариант, можно предусмотреть возможность набивания в
    % передатчике и отбрасывания в приёмнике дополнительных бит в
    % классе Mapper
    if mod(Params.Source.NumBitsPerFrame, ...
            log2(Params.Mapper.ModulationOrder)) > 0
        if strcmp(LogLanguage, 'Russian')
            error(['В модулятор поступает число бит не кратное ', ...
                'log2(M).']);
        else
            error(['The number of bits at the input of the ', ...
                'mapper is not multiple of log2(M).']);
        end
    end

end
    