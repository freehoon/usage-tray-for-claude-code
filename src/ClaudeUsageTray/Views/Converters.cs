using System.Globalization;
using System.Windows;
using System.Windows.Data;

namespace ClaudeUsageTray.Views;

/// <summary>RadioButton group ↔ int property: IsChecked="{Binding X, Converter=…, ConverterParameter=5}".</summary>
internal sealed class IntEqualsConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is int v && int.TryParse(parameter?.ToString(), out var p) && v == p;

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is true && int.TryParse(parameter?.ToString(), out var p) ? p : Binding.DoNothing;
}

internal sealed class BoolToVisibilityConverter : IValueConverter
{
    public bool Invert { get; set; }

    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        (value is true) ^ Invert ? Visibility.Visible : Visibility.Collapsed;

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}
