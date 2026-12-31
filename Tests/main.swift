import Foundation
import CoreGraphics
func hit(_ n:Int,_ m:Int) -> Hit { Hit(number:n,multiplier:m) }
for n in 1...20 {
    for (r,m) in [(130.0,1),(173.0,2),(105.0,3)] {
        precondition(Board.score(Board.target(n,radius:r)) == hit(n,m),"Ring \(m), sector \(n)")
    }
}
let center = Board.target(25, radius: 130)
precondition(center.x == 0 && center.y == 0)
precondition(Board.score(center).value == 50)
precondition(Board.score(CGPoint(x:15,y:0)).value == 25)
precondition(Board.score(CGPoint(x:200,y:0)).value == 0)
func visit(_ hits:[Hit],_ match:inout Match) {
    for h in hits { match.apply(h) }
    match.advance()
}
let miss = Array(repeating:hit(20,0),count:3)
var game = Match(301)
visit(Array(repeating:hit(20,3),count:3),&game)
visit(miss,&game)
visit([hit(20,3),hit(20,3)],&game)
precondition(game.score[0] == 121 && game.player == 1)
visit(miss,&game)
visit([hit(20,3),hit(15,3),hit(8,2)],&game)
precondition(game.winner == 0)
var long = Match(501)
visit([hit(19,2),hit(20,3),hit(25,2)],&long)
precondition(long.score == [353,501])
var c = Match(-1)
visit([hit(20,3),hit(20,2),hit(19,3)],&c)
precondition(c.score[0] == 40)
visit(miss,&c)
visit([hit(18,3),hit(17,3),hit(16,3)],&c)
visit(miss,&c)
visit([hit(15,3),hit(25,2),hit(25,1)],&c)
precondition(c.winner == 0)
func aim(_ delay:Double) -> CGPoint {
    var s = Stroke()
    for i in 0...10 {
        let k = Double(i)
        s.add(CGPoint(x:150-2.7*k,y:500-13.2*k),k*0.016+(i == 0 ? 0 : delay),radius:150)
    }
    return s.aim(radius:150)!
}
let a = aim(0), b = aim(5)
precondition(hypot(a.x-b.x,a.y-b.y)<0.001)
print("OK: 60 sectors, bulls, miss, 301 bust and finish, 501, Cricket, hold time")
