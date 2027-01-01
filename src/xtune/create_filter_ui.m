function uiObj = create_filter_ui(parentTab, filterObj, onChangeCb)
    if isa(filterObj, 'MAFilter')
        uiObj = MAFilterUI(parentTab, filterObj, onChangeCb);
    elseif isa(filterObj, 'FIRFilter')
        uiObj = FIRFilterUI(parentTab, filterObj, onChangeCb);
    elseif isa(filterObj, 'SGolFilter')
        uiObj = SGolFilterUI(parentTab, filterObj, onChangeCb);
    else
        uicontrol('Parent', parentTab, 'Style', 'text', ...
            'String', sprintf('No custom UI defined for %s', class(filterObj)), ...
            'Units', 'normalized', 'Position', [0.08 0.80 0.84 0.10]);
        uiObj = [];
    end
end
