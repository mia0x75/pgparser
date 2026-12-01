package hack

import (
	"bytes"
	"runtime"
	"strings"
	"testing"
	"unsafe"
)

func TestString(t *testing.T) {
	b := []byte("hello world")
	a := String(b)

	if a != "hello world" {
		t.Fatal(a)
	}

	b[0] = 'a'

	if a != "aello world" {
		t.Fatal(a)
	}

	b = append(b, "abc"...)
	if a != "aello world" {
		t.Fatalf("a:%v, b:%v", a, b)
	}
}

func TestByte(t *testing.T) {
	a := "hello world"

	b := Slice(a)

	if !bytes.Equal(b, []byte("hello world")) {
		t.Fatal(string(b))
	}
}

func TestMutable(t *testing.T) {
	a := []byte{'a', 'b', 'c'}
	b := String(a) // b is a mutable string.
	c := string(b) // Warn, c is a mutable string
	if c != "abc" {
		t.Fatalf("assert fail")
	}

	// c changed after a is modified
	a[0] = 's'
	if c != "sbc" {
		t.Fatal("test mutable string fail")
	}
}

func TestSliceContract(t *testing.T) {
	backing := strings.Join([]string{"prefix", "MOCK_TEXT", "suffix"}, "/")
	for _, tc := range []struct {
		name, input, want string
		size              int
	}{
		{"empty", "", "", 0},
		{"empty_window", backing[7:7], "", 0},
		{"ascii", "ASCII", "ASCII", 5},
		{"unicode", "用户", "用户", 6},
		{"arbitrary_bytes", "\x00\xff\x80A", "\x00\xff\x80A", 4},
		{"runtime_text", backing, "prefix/MOCK_TEXT/suffix", 23},
		{"substring", backing[7:16], "MOCK_TEXT", 9},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got := Slice(tc.input)
			if string(got) != tc.want || len(got) != tc.size || cap(got) != tc.size {
				t.Fatalf("byte view = %q, len/cap %d/%d, want %q, %d/%d", got, len(got), cap(got), tc.want, tc.size, tc.size)
			}
			if tc.size == 0 && got != nil {
				t.Fatal("empty PG byte view must be nil")
			}
			if tc.size > 0 && unsafe.SliceData(got) != unsafe.StringData(tc.input) {
				t.Fatal("nonempty byte view does not alias the input string window")
			}
			runtime.KeepAlive(tc.input)
		})
	}
	runtime.KeepAlive(backing)
}

func TestStringContract(t *testing.T) {
	backing := []byte("prefix/MOCK_TEXT/suffix")
	for _, tc := range []struct {
		name  string
		input []byte
		want  string
		size  int
	}{
		{"nil", nil, "", 0},
		{"empty", []byte{}, "", 0},
		{"empty_window", backing[7:7], "", 0},
		{"ascii", []byte("ASCII"), "ASCII", 5},
		{"unicode", []byte("用户"), "用户", 6},
		{"arbitrary_bytes", []byte{0, 255, 128, 'A'}, "\x00\xff\x80A", 4},
		{"window", backing[7:16], "MOCK_TEXT", 9},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got := String(tc.input)
			plain := string(got)
			if got != MutableString(tc.want) || len(got) != tc.size {
				t.Fatalf("string view = %q, len %d, want %q, %d", got, len(got), tc.want, tc.size)
			}
			if tc.size > 0 && (unsafe.StringData(string(got)) != unsafe.SliceData(tc.input) ||
				unsafe.StringData(plain) != unsafe.SliceData(tc.input)) {
				t.Fatal("nonempty named/plain string view does not alias the input byte window")
			}
			runtime.KeepAlive(tc.input)
		})
	}
	runtime.KeepAlive(backing)
}
