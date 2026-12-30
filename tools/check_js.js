// Синтаксическая проверка JS-файла без запуска: cscript //nologo check_js.js <файл.js>
var fs = new ActiveXObject('Scripting.FileSystemObject');
var f = fs.OpenTextFile(WScript.Arguments(0), 1);
var code = f.ReadAll();
f.Close();
try {
  new Function(code);
  WScript.Echo('JS SYNTAX OK (' + code.length + ' chars)');
} catch (e) {
  WScript.Echo('JS SYNTAX ERROR: ' + e.message);
  WScript.Quit(1);
}
