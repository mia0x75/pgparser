package postgres_test

import (
	"testing"

	p "github.com/mia0x75/pgparser/postgres"
)

func TestBaseLocaleFormat(t *testing.T) {
	for _, tt := range []struct{ name, number, precision, want string }{
		{"grouping", "1234567.895", "2", "1,234,567.89"}, {"negative", "-1234.5", "3", "-1,234.500"}, {"fraction", ".5", "2", "0.50"}, {"negative fraction", "-.5", "2", "-0.50"}, {"zero", "0", "2", "0.00"}, {"single digit", "1", "0", "1"}, {"point", ".", "2", "0.00"}, {"trailing point", "12.", "2", "12.00"}, {"number suffix", "12abc", "2", "12.00"}, {"invalid number", "abc", "2", "0.00"}, {"leading space", " 12", "1", "0.0"}, {"precision suffix", "1234.56", "2tail", "1,234.56"}, {"empty precision", "123.45", "", "123"}, {"negative precision", "123.45", "-2", "123"}, {"invalid precision", "123.45", "bad", "123"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			got, err := p.GetLocaleFormatFunction("en_US")(tt.number, tt.precision)
			if err != nil || got != tt.want {
				t.Fatalf("format = %q, %v, want %q", got, err, tt.want)
			}
		})
	}
}

func TestBaseLocaleBoundaries(t *testing.T) {
	for _, tt := range []struct{ name, number, message string }{
		{"empty", "", "number must not be empty"}, {"minus", "-", "number must not be a lone minus sign"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			got, err := p.GetLocaleFormatFunction("en_US")(tt.number, "2")
			if got != "" || err == nil || err.Error() != tt.message {
				t.Fatalf("short input = %q, %v", got, err)
			}
		})
	}
	for _, locale := range []string{"", "EN_US", "zh_CN", "unknown"} {
		t.Run(locale, func(t *testing.T) {
			got, err := p.GetLocaleFormatFunction(locale)("123", "2")
			want := "not support for the specific locale"
			if locale == "zh_CN" {
				want = "not implemented"
			}
			if got != "" || err == nil || err.Error() != want {
				t.Fatalf("locale = %q, %v, want %q", got, err, want)
			}
		})
	}
	got, err := p.GetLocaleFormatFunction("en_US")("1", "18446744073709551616")
	if got != "" || err == nil {
		t.Fatalf("precision overflow = %q, %v", got, err)
	}
}
