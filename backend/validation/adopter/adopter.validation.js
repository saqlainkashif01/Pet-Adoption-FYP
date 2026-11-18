const {adopter}= require("./adopter.schema");
module.exports ={
    addAdoptionValdation:async(req,res,next)=>
        {
            const value= await adopter.validate(req.body);
            if(value.error)
            {
                res.status(400).json(
                    {
                        success: false,
                        responseStatusCode: 400,
                        message: value.error.details[0].message
                    }
                )
            }else{
                next();
            }
        }
}